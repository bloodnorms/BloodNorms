// ============================================================================
// BloodNorms | api/voice-inbound.js
// Twilio Incoming Voice Call Gateway:
// "Hi"/Answer -> [1: Need Blood] or [2: Become a Donor] -> Complete DB Flows
// ============================================================================

const { getSession, saveSession, upsertVoiceCall } = require('./_lib/supabase');
const { toE164, toWhatsAppDigits } = require('./_lib/phone');
const { resolveLocation } = require('./_lib/geo');
const { parseBloodGroup, parseRole, parseNumber, cleanSpokenName } = require('./_lib/ai-parser');
const { startDonorRegistration, handleDonorRegistrationTurn } = require('./_lib/donor-registration');
const {
  getTwilioConfig,
  gatherTwiml,
  hangupTwiml,
  sendTwiml,
} = require('./_lib/twilio');
const { createBloodRequest, formatLiveBanksReply } = require('./emergency-concierge');
const { sendWhatsAppMessage } = require('./whatsapp-sender');

function parseBody(req) {
  if (!req.body) return {};
  if (typeof req.body === 'string') {
    const params = new URLSearchParams(req.body);
    return Object.fromEntries(params.entries());
  }
  return req.body;
}

const ROLE_VOICE_PROMPT =
  'Namaste! Welcome to BloodNorms Emergency Blood Network. Do you need blood for a patient, or do you want to register as a blood donor? Press 1 or say Need Blood. Press 2 or say Become a Donor.';

module.exports = async (req, res) => {
  if (req.method !== 'POST' && req.method !== 'GET') {
    return res.status(405).send('Method Not Allowed');
  }

  const body = req.method === 'POST' ? parseBody(req) : req.query || {};
  const event = req.query?.event;
  const retry = Number(req.query?.retry || 0);
  const callSid = body.CallSid || req.query?.CallSid || `voice_${Date.now()}`;
  const callerPhone = toE164(body.From || body.Caller || '+910000000000');
  const sessionKey = `call:${callSid}`;
  const twilioCfg = getTwilioConfig();
  const selfActionUrl = `${twilioCfg.baseUrl}/api/voice-inbound`;

  // 1. Handle Twilio Call Status Callbacks
  if (event === 'status') {
    await upsertVoiceCall({
      callSid,
      phone: callerPhone,
      direction: 'inbound',
      mode: 'ivr',
      language: 'en',
      durationSeconds: Number(body.CallDuration || body.Duration || 0),
      outcome: body.CallStatus || 'completed',
      meta: { sip_code: body.SipResponseCode || null },
    }).catch(() => {});
    return res.status(200).json({ ok: true });
  }

  const rawInput = (body.Digits || body.SpeechResult || '').trim();
  const isTimeoutRedirect = req.query?.timeout === '1' && !rawInput;

  if (isTimeoutRedirect && retry >= 2) {
    await upsertVoiceCall({
      callSid,
      phone: callerPhone,
      direction: 'inbound',
      outcome: 'no_input_hangup',
    }).catch(() => {});
    return sendTwiml(res, hangupTwiml('We did not hear any response. You can call back anytime or message Hi on WhatsApp. Goodbye!'));
  }

  const session = await getSession(sessionKey);

  // 2. Brand-new incoming phone call ("Hi" equivalent) -> Role Selection
  if (!session && !rawInput) {
    await upsertVoiceCall({
      callSid,
      phone: callerPhone,
      direction: 'inbound',
      mode: 'ivr',
      language: 'en',
      outcome: 'in_progress',
    }).catch(() => {});

    await saveSession({
      sessionKey,
      channel: 'voice_keypad',
      phone: callerPhone,
      state: 'awaiting_role',
      slots: {},
    });

    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: selfActionUrl,
        promptText: ROLE_VOICE_PROMPT,
        numDigits: 1,
        hints: 'need blood, blood needed, become a donor, register donor',
      })
    );
  }

  const state = session?.state || 'awaiting_role';
  const slots = { ...(session?.slots || {}) };

  // 3. Role Selection Turn
  if (state === 'awaiting_role') {
    const role = parseRole(rawInput);
    if (role === 'become_donor') {
      const start = await startDonorRegistration({
        sessionKey,
        channel: 'voice_keypad',
        phone: callerPhone,
      });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: selfActionUrl,
          promptText: start.voicePrompt,
          numDigits: start.numDigits || 1,
          hints: 'agree, yes, cancel, no',
        })
      );
    }

    if (role === 'need_blood') {
      await saveSession({
        sessionKey,
        channel: 'voice_keypad',
        phone: callerPhone,
        state: 'req_blood_group',
        slots: { role: 'need_blood' },
      });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: selfActionUrl,
          promptText:
            'Emergency Blood Request. What blood group does the patient need? Say the group like O positive or B negative, OR press 1 for O positive, 2 for O negative, 3 for A positive, 4 for A negative, 5 for B positive, 6 for B negative, 7 for AB positive, or 8 for AB negative.',
          numDigits: 1,
          hints: 'O positive, O negative, A positive, A negative, B positive, B negative, AB positive, AB negative',
        })
      );
    }

    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
        promptText: `Sorry, I did not catch that. ${ROLE_VOICE_PROMPT}`,
        numDigits: 1,
      })
    );
  }

  // 4. Donor Onboarding Branch (Full Questions Gathered Over Phone Call)
  if (state.startsWith('donor_') && state !== 'donor_completed') {
    const turn = await handleDonorRegistrationTurn({
      session,
      sessionKey,
      channel: 'voice_keypad',
      phone: callerPhone,
      text: rawInput,
    });

    if (turn.hangup) {
      await upsertVoiceCall({
        callSid,
        phone: callerPhone,
        direction: 'inbound',
        outcome: 'donor_registered',
      }).catch(() => {});
      return sendTwiml(res, hangupTwiml(turn.voicePrompt));
    }

    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
        promptText: turn.voicePrompt,
        input: turn.input || 'dtmf speech',
        numDigits: turn.numDigits || null,
        speechTimeout: turn.speechTimeout || 'auto',
        hints: turn.hints || '',
      })
    );
  }

  // 5. Need Blood Branch — Step A: Blood Group
  if (state === 'req_blood_group') {
    const bg = parseBloodGroup(rawInput, true);
    if (!bg) {
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: 'Please say your required blood group or press 1 for O positive, 2 for O negative, 3 for A positive, 4 for A negative, 5 for B positive, 6 for B negative, 7 for AB positive, or 8 for AB negative.',
          numDigits: 1,
        })
      );
    }

    slots.blood_group = bg;
    await saveSession({
      sessionKey,
      channel: 'voice_keypad',
      phone: callerPhone,
      state: 'req_units',
      slots,
    });
    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: selfActionUrl,
        promptText: `Got it, ${bg}. How many units of blood are needed? Say a number or press 1 to 5 on your keypad.`,
        numDigits: 1,
      })
    );
  }

  // Step B: Units Needed
  if (state === 'req_units') {
    const units = parseNumber(rawInput);
    const validUnits = units && units >= 1 && units <= 10 ? Math.round(units) : null;
    if (!validUnits) {
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: 'Please press or say how many units are needed, from 1 to 5.',
          numDigits: 1,
        })
      );
    }

    slots.units = validUnits;
    await saveSession({
      sessionKey,
      channel: 'voice_keypad',
      phone: callerPhone,
      state: 'req_location',
      slots,
    });
    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: selfActionUrl,
        promptText: `${validUnits} unit recorded. Please say the Hospital name and Area, or enter your 6-digit pincode.`,
        input: 'speech dtmf',
        speechTimeout: '2',
      })
    );
  }

  // Step C: Hospital / Location / Pincode
  if (state === 'req_location') {
    if (!rawInput || rawInput.length < 2) {
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: 'Please say the hospital name and city, or enter your 6-digit pincode.',
          input: 'speech dtmf',
          speechTimeout: '2',
        })
      );
    }

    const loc = await resolveLocation(null, rawInput);
    if (!loc.resolved || !loc.lat) {
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: 'Sorry, I could not find that exact location. Please say your Hospital name and City clearly, or enter your 6-digit pincode.',
          input: 'speech dtmf',
          speechTimeout: '2',
        })
      );
    }

    slots.location = loc;
    slots.hospital_raw = rawInput;
    await saveSession({
      sessionKey,
      channel: 'voice_keypad',
      phone: callerPhone,
      state: 'req_patient_name',
      slots,
    });

    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: selfActionUrl,
        promptText: `Location set to ${loc.name}. Finally, please say the patient's first name, or press 1 to alert nearby donors immediately.`,
        input: 'dtmf speech',
        speechTimeout: '2',
      })
    );
  }

  // Step D: Patient Name -> Create Real Request & Fire Instant WhatsApp + Phone Calls!
  if (state === 'req_patient_name') {
    const cleanedName = rawInput === '1' ? 'Patient' : (cleanSpokenName(rawInput) || 'Patient');
    const details = {
      name: cleanedName,
      units: slots.units || 1,
      age: 35,
      hospital: slots.location?.name || slots.hospital_raw || 'Hospital',
      reason: 'Emergency voice request',
      urgency: 'now',
    };

    const [{ created, dispatch }, nearestSpeech] = await Promise.all([
      createBloodRequest({ phone: callerPhone, slots, details, origin: 'voice' }),
      formatLiveBanksReply({
        lat: slots.location?.lat,
        lng: slots.location?.lng,
        locName: slots.location?.name || 'your area',
        bloodGroup: slots.blood_group || 'O+',
        isVoice: true,
      }),
    ]);

    const reqId = created?.id || 'live';
    const count = dispatch?.totalContacted || 0;

    await saveSession({
      sessionKey,
      channel: 'voice_keypad',
      phone: callerPhone,
      state: 'search_active',
      slots: { ...slots, request_id: reqId },
      requestId: created?.id || null,
    });

    await upsertVoiceCall({
      callSid,
      phone: callerPhone,
      direction: 'inbound',
      outcome: 'request_created',
      meta: { request_id: reqId, donors_contacted: count },
    }).catch(() => {});

    // Also send caller their Live Tracking card on WhatsApp!
    sendWhatsAppMessage(toWhatsAppDigits(callerPhone), {
      text:
        `🚨 *VOICE EMERGENCY REQUEST LIVE!* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
        `• 🩸 *Blood Group:* *${slots.blood_group || 'O+'}* (${details.units} unit/s)\n` +
        `• 🏥 *Location:* ${details.hospital}\n` +
        `• 📲 *${count} nearby verified donor(s)* are being alerted via **WhatsApp + Phone Call** right now.\n\n` +
        `📱 *Live Tracking & Accepted Donors:*\n👉 https://bloodnorms.vercel.app/#/track/${reqId}`,
      buttons: created ? [{ id: `btn_search_stop_${reqId}`, title: '🛑 Stop Searching' }] : undefined,
      eventType: 'voice_requester_summary',
    }).catch(() => {});

    const donorMsg =
      count > 0
        ? `We have just alerted ${count} nearby verified donors via both WhatsApp and automated phone calls.`
        : 'We have posted your emergency request on the BloodNorms live network.';

    return sendTwiml(
      res,
      hangupTwiml(
        `Emergency request activated for ${slots.blood_group || 'blood'}, ${details.units} unit near ${details.hospital}. ${nearestSpeech} ${donorMsg} We have sent your live tracking link to your WhatsApp. Goodbye and take care!`
      )
    );
  }

  return sendTwiml(res, hangupTwiml('Thank you for calling BloodNorms. Goodbye!'));
};
