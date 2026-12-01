// ============================================================================
// BloodNorms | api/voice-inbound.js
// Natural Human-Like AI Voice Gateway (Zero "Press 1 / Press 2" Menus):
// Answer -> Ask Language (EN/HI/TE) -> Natural Conversation (Need Blood / Become Donor)
// ============================================================================

const { getSession, saveSession, upsertVoiceCall } = require('./_lib/supabase');
const { toE164, toWhatsAppDigits } = require('./_lib/phone');
const { resolveLocation } = require('./_lib/geo');
const {
  parseBloodGroup,
  parseRole,
  parseNumber,
  parseLanguageChoice,
  cleanSpokenName,
} = require('./_lib/ai-parser');
const {
  getCopy,
  converseVoiceTurn,
  localizeVoiceAnnouncement,
} = require('./_lib/ai-voice-brain');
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
    return Object.fromEntries(new URLSearchParams(req.body).entries());
  }
  return req.body;
}

const LANGUAGE_GREETING =
  "Namaste! I'm Priya from BloodNorms Emergency Blood Network. Which language would you like me to speak with you in today — English, Hindi, or Telugu?";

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
      mode: 'voice_ai',
      durationSeconds: Number(body.CallDuration || body.Duration || 0),
      outcome: body.CallStatus || 'completed',
      meta: { sip_code: body.SipResponseCode || null },
    }).catch(() => {});
    return res.status(200).json({ ok: true });
  }

  const rawInput = (body.SpeechResult || body.Digits || '').trim();
  const isTimeoutRedirect = req.query?.timeout === '1' && !rawInput;
  const session = await getSession(sessionKey);
  let lang = session?.language || 'en';
  let copy = getCopy(lang);

  if (isTimeoutRedirect && retry >= 2) {
    await upsertVoiceCall({
      callSid,
      phone: callerPhone,
      direction: 'inbound',
      language: lang,
      outcome: 'no_input_hangup',
    }).catch(() => {});
    return sendTwiml(res, hangupTwiml(copy.noInputBye, lang));
  }

  // 2. Brand-new incoming phone call -> Immediately ask spoken language preference!
  if (!session && !rawInput) {
    await upsertVoiceCall({
      callSid,
      phone: callerPhone,
      direction: 'inbound',
      mode: 'voice_ai',
      language: 'en',
      outcome: 'in_progress',
    }).catch(() => {});

    await saveSession({
      sessionKey,
      channel: 'voice_ai',
      phone: callerPhone,
      state: 'awaiting_language',
      slots: {},
      language: 'en',
    });

    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: selfActionUrl,
        promptText: LANGUAGE_GREETING,
        lang: 'en',
        hints: 'English, Hindi, Telugu, speak Hindi, speak Telugu, తెలుగు, हिन्दी',
      })
    );
  }

  let state = session?.state || 'awaiting_language';
  const slots = { ...(session?.slots || {}) };

  // 3. Language Detection Turn (First natural spoken reply)
  if (state === 'awaiting_language') {
    let chosenLang = parseLanguageChoice(rawInput);
    const earlyRole = parseRole(rawInput);

    let aiRole = null;
    const hasExtraContext = rawInput.split(/\s+/).filter(Boolean).length >= 3;
    if (!chosenLang || (!earlyRole && hasExtraContext)) {
      const turn = await converseVoiceTurn({
        mode: 'inbound_greeting',
        step: 'choose_language',
        lang: chosenLang || 'en',
        userSpeech: rawInput,
        slots: {},
        contextSummary: 'ONLY set role if the caller explicitly asked for blood or asked to become a donor. If they only named a language, set role=null.',
        defaultReply: '',
      });
      if (turn?.detectedLang) chosenLang = chosenLang || turn.detectedLang;
      if (hasExtraContext && turn?.ai?.role && turn.ai.role !== 'null') {
        aiRole = turn.ai.role;
        if (turn.ai.blood_group) slots.blood_group = turn.ai.blood_group;
        if (Number(turn.ai.units) > 0) slots.units = Math.round(Number(turn.ai.units));
      }
    }

    if (!chosenLang && !earlyRole && !aiRole) {
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: "Sorry, could you please tell me which language you prefer — English, Hindi, or Telugu?",
          lang: 'en',
          hints: 'English, Hindi, Telugu',
        })
      );
    }

    lang = chosenLang || 'en';
    copy = getCopy(lang);

    await upsertVoiceCall({
      callSid,
      phone: callerPhone,
      direction: 'inbound',
      mode: 'voice_ai',
      language: lang,
      outcome: 'in_progress',
    }).catch(() => {});

    const resolvedRole = earlyRole || (aiRole === 'become_donor' || aiRole === 'need_blood' ? aiRole : null);
    if (resolvedRole === 'become_donor') {
      const start = await startDonorRegistration({
        sessionKey,
        channel: 'voice_ai',
        phone: callerPhone,
        lang,
      });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: selfActionUrl,
          promptText: start.voicePrompt,
          lang,
        })
      );
    }

    if (resolvedRole === 'need_blood') {
      slots.role = 'need_blood';
      const nextState = slots.blood_group ? (slots.units ? 'req_location' : 'req_units') : 'req_blood_group';
      await saveSession({
        sessionKey,
        channel: 'voice_ai',
        phone: callerPhone,
        state: nextState,
        slots,
        language: lang,
      });
      const nextPrompt =
        nextState === 'req_blood_group'
          ? copy.reqBloodGroup
          : nextState === 'req_units'
          ? copy.reqUnits(slots.blood_group)
          : copy.reqLocation(slots.units);
      return sendTwiml(res, gatherTwiml({ actionUrl: selfActionUrl, promptText: nextPrompt, lang }));
    }

    await saveSession({
      sessionKey,
      channel: 'voice_ai',
      phone: callerPhone,
      state: 'awaiting_role',
      slots,
      language: lang,
    });
    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: selfActionUrl,
        promptText: copy.askRole,
        lang,
        hints: 'need blood, urgent blood, become a donor, donate blood',
      })
    );
  }

  // 4. Role Selection Turn (Natural conversation in chosen language)
  if (state === 'awaiting_role') {
    const turn = await converseVoiceTurn({
      mode: 'inbound_triage',
      step: 'need_blood_or_donor',
      lang,
      userSpeech: rawInput,
      slots,
      defaultReply: copy.askRole,
    });

    const role = parseRole(rawInput) || turn?.ai?.role;
    if (role === 'become_donor') {
      const start = await startDonorRegistration({
        sessionKey,
        channel: 'voice_ai',
        phone: callerPhone,
        lang,
      });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: selfActionUrl,
          promptText: start.voicePrompt,
          lang,
        })
      );
    }

    if (role === 'need_blood') {
      const ai = turn?.ai || {};
      const bg = parseBloodGroup(rawInput, false) || ai.blood_group;
      const units = ai.units ? Math.round(Number(ai.units)) : null;
      if (bg) slots.blood_group = bg;
      if (units && units >= 1 && units <= 10) slots.units = units;
      slots.role = 'need_blood';

      let nextState = 'req_blood_group';
      let prompt = copy.reqBloodGroup;
      if (slots.blood_group && slots.units) {
        nextState = 'req_location';
        prompt = copy.reqLocation(slots.units);
      } else if (slots.blood_group) {
        nextState = 'req_units';
        prompt = copy.reqUnits(slots.blood_group);
      }

      await saveSession({
        sessionKey,
        channel: 'voice_ai',
        phone: callerPhone,
        state: nextState,
        slots,
        language: lang,
      });
      return sendTwiml(res, gatherTwiml({ actionUrl: selfActionUrl, promptText: prompt, lang }));
    }

    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
        promptText: turn?.reply || copy.askRole,
        lang,
      })
    );
  }

  // 5. Donor Onboarding Branch (Full Conversational Flow in Caller's Language)
  if (state.startsWith('donor_') && state !== 'donor_completed') {
    const turn = await handleDonorRegistrationTurn({
      session,
      sessionKey,
      channel: 'voice_ai',
      phone: callerPhone,
      text: rawInput,
    });

    if (turn.hangup) {
      await upsertVoiceCall({
        callSid,
        phone: callerPhone,
        direction: 'inbound',
        language: lang,
        outcome: 'donor_registered',
      }).catch(() => {});
      return sendTwiml(res, hangupTwiml(turn.voicePrompt, lang));
    }

    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
        promptText: turn.voicePrompt,
        lang,
        hints: turn.hints || '',
      })
    );
  }

  // 6. Need Blood Branch — Conversational Extraction
  if (state === 'req_blood_group' || state === 'req_units' || state === 'req_location' || state === 'req_patient_name') {
    const turn = await converseVoiceTurn({
      mode: 'emergency_blood_request',
      step: state,
      lang,
      userSpeech: rawInput,
      slots,
      defaultReply: '',
    });
    const ai = turn?.ai || {};

    if (!slots.blood_group) {
      slots.blood_group = parseBloodGroup(rawInput, false) || ai.blood_group || null;
    }
    if (!slots.units && (state === 'req_units' || ai.units)) {
      const u = ai.units ? Number(ai.units) : parseNumber(rawInput);
      if (u && u >= 1 && u <= 10) slots.units = Math.round(u);
    }

    // Check location if we're at req_location OR caller already gave hospital/location early
    if ((state === 'req_location' || ai.hospital || ai.location_text) && !slots.location?.lat) {
      const locCandidate = [ai.hospital, ai.location_text].filter(Boolean).join(', ') || (state === 'req_location' ? rawInput : '');
      if (locCandidate && locCandidate.length >= 2) {
        const loc = await resolveLocation(null, locCandidate);
        if (loc.resolved && loc.lat) {
          slots.location = loc;
          slots.hospital_raw = ai.hospital || locCandidate;
        }
      }
    }

    if (state === 'req_patient_name' || ai.patient_name) {
      const pName = ai.patient_name || cleanSpokenName(rawInput);
      if (pName && pName.length >= 2) {
        slots.patient_name = pName;
      }
    }

    // Advance to the next missing field smoothly
    if (!slots.blood_group) {
      await saveSession({ sessionKey, channel: 'voice_ai', phone: callerPhone, state: 'req_blood_group', slots, language: lang });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: turn?.reply || copy.reqBloodGroup,
          lang,
        })
      );
    }

    if (!slots.units) {
      await saveSession({ sessionKey, channel: 'voice_ai', phone: callerPhone, state: 'req_units', slots, language: lang });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: turn?.reply || copy.reqUnits(slots.blood_group),
          lang,
        })
      );
    }

    if (!slots.location?.lat) {
      const nextPrompt =
        state === 'req_location'
          ? (turn?.reply || copy.reqLocationUnclear)
          : copy.reqLocation(slots.units);
      await saveSession({ sessionKey, channel: 'voice_ai', phone: callerPhone, state: 'req_location', slots, language: lang });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: nextPrompt,
          lang,
          speechTimeout: '2',
        })
      );
    }

    if (!slots.patient_name) {
      await saveSession({ sessionKey, channel: 'voice_ai', phone: callerPhone, state: 'req_patient_name', slots, language: lang });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: copy.reqPatientName(slots.location.name || 'your hospital'),
          lang,
          speechTimeout: '2',
        })
      );
    }

    // All slots collected -> Create Real Request & Fire Instant WhatsApp + AI Calls!
    const details = {
      name: slots.patient_name || 'Patient',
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
      channel: 'voice_ai',
      phone: callerPhone,
      state: 'search_active',
      slots: { ...slots, request_id: reqId },
      requestId: created?.id || null,
      language: lang,
    });

    await upsertVoiceCall({
      callSid,
      phone: callerPhone,
      direction: 'inbound',
      language: lang,
      outcome: 'request_created',
      meta: { request_id: reqId, donors_contacted: count },
    }).catch(() => {});

    sendWhatsAppMessage(toWhatsAppDigits(callerPhone), {
      text:
        `🚨 *VOICE EMERGENCY REQUEST LIVE!* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
        `• 🩸 *Blood Group:* *${slots.blood_group || 'O+'}* (${details.units} unit/s)\n` +
        `• 🏥 *Location:* ${details.hospital}\n` +
        `• 📲 *${count} nearby verified donor(s)* are being alerted via **WhatsApp + AI Phone Call** right now.\n\n` +
        `📱 *Live Tracking & Accepted Donors:*\n👉 https://bloodnorms.vercel.app/#/track/${reqId}`,
      buttons: created ? [{ id: `btn_search_stop_${reqId}`, title: '🛑 Stop Searching' }] : undefined,
      eventType: 'voice_requester_summary',
    }).catch(() => {});

    const donorMsg =
      count > 0
        ? `We have just alerted ${count} nearby verified donors via both WhatsApp and automated AI phone calls.`
        : 'We have posted your emergency request on the BloodNorms live network.';

    const englishFinale =
      `Emergency request activated for ${details.name}: ${slots.blood_group}, ${details.units} unit near ${details.hospital}. ${nearestSpeech} ${donorMsg} I have sent your live tracking link to your WhatsApp right now. Take care and stay strong!`;
    const spokenFinale = await localizeVoiceAnnouncement(englishFinale, lang);

    return sendTwiml(res, hangupTwiml(spokenFinale, lang));
  }

  return sendTwiml(res, hangupTwiml(copy.noInputBye, lang));
};
