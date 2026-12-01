// ============================================================================
// BloodNorms | api/voice-donor-outbound.js
// Twilio Outbound Human-Like AI Donor Call:
// Picks up -> Asks Preferred Language -> Speaks Patient Emergency Naturally in
// EN/HI/TE -> Handles Questions + Safety Check -> Syncs WhatsApp Immediately!
// ============================================================================

const { sbFetch, upsertVoiceCall } = require('./_lib/supabase');
const { parseYesNo, parseLanguageChoice } = require('./_lib/ai-parser');
const { getCopy, converseVoiceTurn } = require('./_lib/ai-voice-brain');
const {
  getTwilioConfig,
  gatherTwiml,
  hangupTwiml,
  sendTwiml,
} = require('./_lib/twilio');
const { confirmContactByChannel } = require('./donor-dispatch');

function parseBody(req) {
  if (!req.body) return {};
  if (typeof req.body === 'string') {
    return Object.fromEntries(new URLSearchParams(req.body).entries());
  }
  return req.body;
}

module.exports = async (req, res) => {
  if (req.method !== 'POST' && req.method !== 'GET') {
    return res.status(405).send('Method Not Allowed');
  }

  const body = req.method === 'POST' ? parseBody(req) : req.query || {};
  const contactId = req.query?.contactId || body.contactId || '';
  const requestId = req.query?.requestId || body.requestId || '';
  const step = req.query?.step || 'lang';
  const event = req.query?.event || '';
  const retry = Number(req.query?.retry || 0);
  let lang = req.query?.lang || 'en';
  const callSid = body.CallSid || '';
  const twilioCfg = getTwilioConfig();

  // 1. Handle Twilio Call Status Callbacks (initiated, ringing, answered, completed, busy, no-answer)
  if (event === 'status') {
    const callStatus = body.CallStatus || 'completed';
    const duration = Number(body.CallDuration || body.Duration || 0);
    await upsertVoiceCall({
      callSid,
      phone: body.To || '+910000000000',
      direction: 'outbound',
      mode: 'voice_ai',
      durationSeconds: duration,
      outcome: callStatus,
      meta: { contact_id: contactId, request_id: requestId },
    }).catch(() => {});

    if (contactId && ['busy', 'no-answer', 'failed', 'canceled'].includes(callStatus)) {
      const cCheck = await sbFetch(
        `/rest/v1/request_contacts?id=eq.${encodeURIComponent(contactId)}&select=status&limit=1`
      );
      const currStatus = cCheck.ok && cCheck.data?.[0]?.status;
      if (['calling', 'contacting', 'queued'].includes(currStatus)) {
        await sbFetch(`/rest/v1/request_contacts?id=eq.${encodeURIComponent(contactId)}`, {
          method: 'PATCH',
          headers: { Prefer: 'return=minimal' },
          body: {
            channel_status_call: callStatus,
            updated_at: new Date().toISOString(),
          },
        }).catch(() => {});
      }
    }
    return res.status(200).json({ ok: true });
  }

  let copy = getCopy(lang);
  if (!contactId) {
    return sendTwiml(res, hangupTwiml(copy.noInputBye, lang));
  }

  // 2. Load current contact + request + donor state from Supabase
  const cRes = await sbFetch(
    `/rest/v1/request_contacts?id=eq.${encodeURIComponent(contactId)}&select=*,requests(*),donors(id,first_name,full_name,blood_group,phone)&limit=1`
  );
  if (!cRes.ok || !Array.isArray(cRes.data) || cRes.data.length === 0) {
    return sendTwiml(res, hangupTwiml(copy.noInputBye, lang));
  }

  const contact = cRes.data[0];
  const reqRow = contact.requests || {};
  const donor = contact.donors || {};
  const donorName = donor.first_name || donor.full_name || 'Friend';
  const bloodGroup = reqRow.blood_group || 'blood';
  const hospital = reqRow.hospital_name || reqRow.hospital_area || 'a nearby hospital';
  const distKm = Number(contact.distance_km ?? contact.ring_km ?? 1.0).toFixed(1);
  const units = reqRow.units_needed || 1;
  const resolvedRequestId = requestId || contact.request_id;
  const baseUrl = `${twilioCfg.baseUrl}/api/voice-donor-outbound?contactId=${encodeURIComponent(contact.id)}&requestId=${encodeURIComponent(resolvedRequestId)}`;

  // Guard 1: Donor already replied on WhatsApp moments ago!
  if (['accepted', 'declined', 'ineligible', 'on_the_way', 'arrived', 'donated'].includes(contact.status)) {
    return sendTwiml(
      res,
      hangupTwiml(copy.alreadyResponded(donorName, contact.confirmed_channel), lang)
    );
  }

  // Guard 2: Request is already closed or has enough donors
  if (['enough_donors', 'fulfilled', 'cancelled', 'expired'].includes(reqRow.status)) {
    return sendTwiml(res, hangupTwiml(copy.enoughDonors(donorName), lang));
  }

  const rawInput = (body.SpeechResult || body.Digits || '').trim();
  const isTimeout = req.query?.timeout === '1' && !rawInput;

  if (isTimeout && retry >= 1) {
    await sbFetch(`/rest/v1/request_contacts?id=eq.${encodeURIComponent(contact.id)}`, {
      method: 'PATCH',
      headers: { Prefer: 'return=minimal' },
      body: { channel_status_call: 'no_input_on_call', updated_at: new Date().toISOString() },
    }).catch(() => {});
    return sendTwiml(res, hangupTwiml(copy.noInputOfferEnd, lang));
  }

  // 3. Step 0 ('lang') — First thing when donor picks up: ask preferred language naturally!
  if (step === 'lang') {
    if (!rawInput) {
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${baseUrl}&step=lang`,
          promptText: `Namaste ${donorName}, this is Priya calling urgently from BloodNorms. Which language would you prefer to speak in — English, Hindi, or Telugu?`,
          lang: 'en',
          timeout: 6,
          hints: 'English, Hindi, Telugu, తెలుగు, हिन्दी',
        })
      );
    }

    // Detect chosen language (and check if caller also immediately gave availability)
    let chosenLang = parseLanguageChoice(rawInput);
    const immediateDecision = parseYesNo(rawInput);
    if (!chosenLang) {
      const turn = await converseVoiceTurn({
        mode: 'outbound_language',
        step: 'choose_language',
        lang: 'en',
        userSpeech: rawInput,
        slots: { donorName },
        defaultReply: '',
      });
      chosenLang = turn?.detectedLang || 'en';
    }
    lang = chosenLang;
    copy = getCopy(lang);

    if (callSid) {
      await upsertVoiceCall({
        callSid,
        phone: donor.phone || '+910000000000',
        direction: 'outbound',
        mode: 'voice_ai',
        language: lang,
        outcome: 'in_progress',
      }).catch(() => {});
    }

    if (immediateDecision === true) {
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${baseUrl}&step=eligibility&lang=${lang}`,
          promptText: `${copy.offerIntro({ donorName, hospital, distKm, units, bloodGroup })} ${copy.offerSafetyCheck(donorName)}`,
          lang,
          timeout: 7,
        })
      );
    }

    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${baseUrl}&step=offer&lang=${lang}`,
        promptText: copy.offerIntro({ donorName, hospital, distKm, units, bloodGroup }),
        lang,
        timeout: 7,
        hints: 'yes, sure, I can donate, where, how far, no, busy',
      })
    );
  }

  // 4. Step 1 ('offer') — Conversational Offer & Questions (Zero "Press 1 / Press 2")
  if (step === 'offer') {
    if (!rawInput) {
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${baseUrl}&step=offer&lang=${lang}`,
          promptText: copy.offerIntro({ donorName, hospital, distKm, units, bloodGroup }),
          lang,
          timeout: 7,
        })
      );
    }

    let decision = parseYesNo(rawInput);
    let aiTurn = null;
    if (decision === null) {
      aiTurn = await converseVoiceTurn({
        mode: 'outbound_donor_offer',
        step: 'asking_if_donor_can_donate',
        lang,
        userSpeech: rawInput,
        slots: { donorName, hospital, distKm, units, bloodGroup },
        contextSummary: `Patient is at ${hospital} (${distKm} km away), needs ${units} unit(s) of ${bloodGroup} blood urgently right now. Answer any donor question concisely and ask kindly if they can donate today.`,
        defaultReply: copy.offerIntro({ donorName, hospital, distKm, units, bloodGroup }),
      });
      if (aiTurn?.ai?.intent === 'accept') decision = true;
      else if (aiTurn?.ai?.intent === 'decline') decision = false;
    }

    if (decision === true) {
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${baseUrl}&step=eligibility&lang=${lang}`,
          promptText: copy.offerSafetyCheck(donorName),
          lang,
          timeout: 7,
          hints: 'yes, healthy, fine, no fever, eligible, haan, avunu, no',
        })
      );
    }

    if (decision === false) {
      await confirmContactByChannel({
        contactId: contact.id,
        requestId: resolvedRequestId,
        decision: 'declined',
        channel: 'voice',
      });
      return sendTwiml(res, hangupTwiml(copy.offerDeclined(donorName), lang));
    }

    // Donor asked a question or spoke ambiguously -> AI responds warmly like a real human!
    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${baseUrl}&step=offer&lang=${lang}&retry=${retry + 1}`,
        promptText: aiTurn?.reply || copy.offerIntro({ donorName, hospital, distKm, units, bloodGroup }),
        lang,
        timeout: 7,
      })
    );
  }

  // 5. Step 2 ('eligibility') — Natural Clinical Check -> Confirm & Sync WhatsApp!
  if (step === 'eligibility') {
    let eligible = parseYesNo(rawInput);
    let aiTurn = null;
    if (eligible === null) {
      aiTurn = await converseVoiceTurn({
        mode: 'outbound_donor_safety',
        step: 'confirming_healthy_to_donate',
        lang,
        userSpeech: rawInput,
        slots: { donorName, hospital },
        contextSummary: 'Donor already offered to help; confirm they are healthy (no fever, no alcohol in 24h, waited 90 days since last donation) so we can issue their Donor Pass.',
        defaultReply: copy.offerSafetyCheck(donorName),
      });
      if (aiTurn?.ai?.intent === 'accept' || aiTurn?.ai?.health_clear === true) eligible = true;
      else if (aiTurn?.ai?.intent === 'decline' || aiTurn?.ai?.health_clear === false) eligible = false;
    }

    if (eligible === true) {
      const confirmed = await confirmContactByChannel({
        contactId: contact.id,
        requestId: resolvedRequestId,
        decision: 'accepted',
        channel: 'voice',
        answers: {
          channel: 'voice_ai',
          language: lang,
          ninety_days_clear: true,
          feeling_healthy: true,
        },
      });
      const spacedCode = String(confirmed.code || contact.donation_code || '123456')
        .split('')
        .join(' ');
      return sendTwiml(
        res,
        hangupTwiml(copy.offerConfirmed(donorName, spacedCode, hospital), lang)
      );
    }

    if (eligible === false) {
      await confirmContactByChannel({
        contactId: contact.id,
        requestId: resolvedRequestId,
        decision: 'ineligible',
        channel: 'voice',
        answers: { channel: 'voice_ai', language: lang, failed_voice_check: true },
      });
      return sendTwiml(res, hangupTwiml(copy.offerIneligible(donorName), lang));
    }

    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${baseUrl}&step=eligibility&lang=${lang}&retry=${retry + 1}`,
        promptText: aiTurn?.reply || copy.offerSafetyCheck(donorName),
        lang,
        timeout: 6,
      })
    );
  }

  return sendTwiml(res, hangupTwiml(copy.noInputOfferEnd, lang));
};
