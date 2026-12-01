// ============================================================================
// BloodNorms | api/voice-donor-outbound.js
// Twilio Outbound Human-Like AI Donor Call:
// Picks up -> Asks Preferred Language -> Speaks Patient Emergency Naturally in
// EN/HI/TE -> Handles Questions + Safety Check -> Syncs WhatsApp Immediately!
// ============================================================================

const { sbFetch, getSession, saveSession, upsertVoiceCall } = require('./_lib/supabase');
const { parseYesNo, parseLanguageChoice, isQuestionOrConditional } = require('./_lib/ai-parser');
const { getCopy, converseVoiceTurn, mergeAnswerAndNextPrompt } = require('./_lib/ai-voice-brain');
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
  const outboundSessionKey = `out:${contact.id}`;
  const outSess = await getSession(outboundSessionKey);
  const outSlots = { ...(outSess?.slots || {}) };
  const history = Array.isArray(outSlots.history) ? [...outSlots.history] : [];
  if (rawInput) history.push({ role: 'donor', text: rawInput });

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
          promptText: `Namaste ${donorName}, this is Priya calling urgently from BloodNorms. Which language would you prefer — English, Hindi, or Telugu?`,
          lang: 'en',
          timeout: 7,
          speechTimeout: '1',
          hints: 'English, Hindi, Telugu, తెలుగు, हिन्दी',
        })
      );
    }

    // Detect chosen language (and check if caller also immediately gave availability or asked a question)
    let chosenLang = parseLanguageChoice(rawInput);
    const hasQuestion = isQuestionOrConditional(rawInput);
    const wordCount = rawInput.split(/\s+/).filter(Boolean).length;
    const immediateDecision = !hasQuestion && wordCount <= 3 ? parseYesNo(rawInput) : null;
    let aiLangTurn = null;
    if (!chosenLang || hasQuestion || wordCount >= 3) {
      aiLangTurn = await converseVoiceTurn({
        mode: 'outbound_language',
        step: 'choose_language',
        lang: chosenLang || 'en',
        userSpeech: rawInput,
        slots: { donorName, hospital, distKm, units, bloodGroup },
        history,
        contextSummary: `Urgent patient at ${hospital} (${distKm} km away) needs ${units} unit of ${bloodGroup} blood. Put any answer to donor questions in direct_answer.`,
        defaultReply: '',
      });
      chosenLang = chosenLang || aiLangTurn?.detectedLang || 'en';
    }
    lang = chosenLang;
    copy = getCopy(lang);

    if (immediateDecision === true || aiLangTurn?.ai?.intent === 'accept') {
      const nextPrompt = mergeAnswerAndNextPrompt(aiLangTurn?.directAnswer, copy.offerSafetyCheck(donorName));
      await Promise.all([
        callSid
          ? upsertVoiceCall({
              callSid,
              phone: donor.phone || '+910000000000',
              direction: 'outbound',
              mode: 'voice_ai',
              language: lang,
              outcome: 'in_progress',
            }).catch(() => {})
          : Promise.resolve(),
        saveSession({ sessionKey: outboundSessionKey, channel: 'voice_ai', phone: donor.phone || '+910000000000', state: 'eligibility', slots: { history: [...history, { role: 'priya', text: nextPrompt }].slice(-6) }, language: lang }),
      ]);
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${baseUrl}&step=eligibility&lang=${lang}`,
          promptText: nextPrompt,
          lang,
          timeout: 7,
          speechTimeout: '1',
          hints: 'yes, healthy, fine, no fever, fit, అవును, బాగున్నాను, हाँ, ठीक हूँ',
        })
      );
    }

    const introPrompt = mergeAnswerAndNextPrompt(
      aiLangTurn?.directAnswer,
      copy.offerIntro({ donorName, hospital, distKm, units, bloodGroup })
    );
    await Promise.all([
      callSid
        ? upsertVoiceCall({
            callSid,
            phone: donor.phone || '+910000000000',
            direction: 'outbound',
            mode: 'voice_ai',
            language: lang,
            outcome: 'in_progress',
          }).catch(() => {})
        : Promise.resolve(),
      saveSession({ sessionKey: outboundSessionKey, channel: 'voice_ai', phone: donor.phone || '+910000000000', state: 'offer', slots: { history: [...history, { role: 'priya', text: introPrompt }].slice(-6) }, language: lang }),
    ]);
    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${baseUrl}&step=offer&lang=${lang}`,
        promptText: introPrompt,
        lang,
        timeout: 7,
        speechTimeout: '1',
        hints: 'yes, sure, I can donate, where, how far, no, busy, అవును, కాదు, हाँ, नहीं',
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
          speechTimeout: '1',
          hints: 'yes, sure, I can donate, where, how far, no, busy, అవును, కాదు, हाँ, नहीं',
        })
      );
    }

    const hasQuestion = isQuestionOrConditional(rawInput);
    const wordCount = rawInput.split(/\s+/).filter(Boolean).length;
    let decision = !hasQuestion && wordCount <= 3 ? parseYesNo(rawInput) : null;
    let aiTurn = null;
    if (decision === null) {
      aiTurn = await converseVoiceTurn({
        mode: 'outbound_donor_offer',
        step: 'asking_if_donor_can_donate',
        lang,
        userSpeech: rawInput,
        slots: { donorName, hospital, distKm, units, bloodGroup },
        history,
        contextSummary: `Patient is at ${hospital} (${distKm} km away), needs ${units} unit(s) of ${bloodGroup} blood right now. Requester phone: ${reqRow.requester_phone || 'available after confirm'}. No 3-month waiting period blocks donations. Put direct answer to donor's question in direct_answer, or set intent accept/decline if unambiguous.`,
        defaultReply: copy.offerIntro({ donorName, hospital, distKm, units, bloodGroup }),
      });
      if (!hasQuestion && aiTurn?.ai?.intent === 'accept') decision = true;
      else if (aiTurn?.ai?.intent === 'decline') decision = false;
      if (aiTurn?.detectedLang) {
        lang = aiTurn.detectedLang;
        copy = getCopy(lang);
      }
    }

    if (decision === true) {
      const safetyPrompt = mergeAnswerAndNextPrompt(aiTurn?.directAnswer, copy.offerSafetyCheck(donorName));
      await saveSession({ sessionKey: outboundSessionKey, channel: 'voice_ai', phone: donor.phone || '+910000000000', state: 'eligibility', slots: { history: [...history, { role: 'priya', text: safetyPrompt }].slice(-6) }, language: lang });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${baseUrl}&step=eligibility&lang=${lang}`,
          promptText: safetyPrompt,
          lang,
          timeout: 7,
          speechTimeout: '1',
          hints: 'yes, healthy, fine, no fever, fit, అవును, బాగున్నాను, haan, avunu, no',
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
      return sendTwiml(res, hangupTwiml(aiTurn?.reply || copy.offerDeclined(donorName), lang));
    }

    // Donor asked a question or spoke conversationally -> AI answers warmly and stays attentive!
    const conversationalReply = aiTurn?.reply || copy.offerIntro({ donorName, hospital, distKm, units, bloodGroup });
    await saveSession({ sessionKey: outboundSessionKey, channel: 'voice_ai', phone: donor.phone || '+910000000000', state: 'offer', slots: { history: [...history, { role: 'priya', text: conversationalReply }].slice(-6) }, language: lang });
    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${baseUrl}&step=offer&lang=${lang}&retry=${retry + 1}`,
        promptText: conversationalReply,
        lang,
        timeout: 7,
        speechTimeout: '1',
        hints: 'yes, I can donate, no, busy, అవును, కాదు, हाँ, नहीं',
      })
    );
  }

  // 5. Step 2 ('eligibility') — Natural Clinical Check (No 90-day block!) -> Confirm & Sync WhatsApp!
  if (step === 'eligibility') {
    const hasQuestion = isQuestionOrConditional(rawInput);
    const wordCount = rawInput.split(/\s+/).filter(Boolean).length;
    let eligible = !hasQuestion && wordCount <= 3 ? parseYesNo(rawInput) : null;
    let aiTurn = null;
    if (eligible === null) {
      aiTurn = await converseVoiceTurn({
        mode: 'outbound_donor_safety',
        step: 'confirming_healthy_to_donate',
        lang,
        userSpeech: rawInput,
        slots: { donorName, hospital },
        history,
        contextSummary: 'Donor already offered to help; confirm ONLY immediate wellness today (no active fever/cold or alcohol in 24h) so we can issue their Donor Pass. There is NO 3-month / 90-day waiting block after past donations or acceptances.',
        defaultReply: copy.offerSafetyCheck(donorName),
      });
      if (!hasQuestion && (aiTurn?.ai?.intent === 'accept' || aiTurn?.ai?.health_clear === true)) eligible = true;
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
          ready_today: true,
          consecutive_accept_allowed: true,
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
      return sendTwiml(res, hangupTwiml(aiTurn?.reply || copy.offerIneligible(donorName), lang));
    }

    const nextSafetyReply = aiTurn?.reply || copy.offerSafetyCheck(donorName);
    await saveSession({ sessionKey: outboundSessionKey, channel: 'voice_ai', phone: donor.phone || '+910000000000', state: 'eligibility', slots: { history: [...history, { role: 'priya', text: nextSafetyReply }].slice(-6) }, language: lang });
    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${baseUrl}&step=eligibility&lang=${lang}&retry=${retry + 1}`,
        promptText: nextSafetyReply,
        lang,
        timeout: 7,
        speechTimeout: '1',
        hints: 'yes, fit, healthy, no fever, అవును, బాగున్నాను, haan, nahi',
      })
    );
  }

  return sendTwiml(res, hangupTwiml(copy.noInputOfferEnd, lang));
};
