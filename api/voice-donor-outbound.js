// ============================================================================
// BloodNorms | api/voice-donor-outbound.js
// Twilio Outbound Human-Like AI Donor Call:
// Picks up -> Asks Preferred Language -> Speaks Patient Emergency Naturally in
// EN/HI/TE -> Handles Questions + Safety Check -> Syncs WhatsApp Immediately!
// ============================================================================

const { sbFetch, getSession, saveSession, upsertVoiceCall } = require('./_lib/supabase');
const {
  parseYesNo,
  hasHealthDeferralPhrase,
  parseLanguageChoice,
  isQuestionOrConditional,
} = require('./_lib/ai-parser');
const { getCopy, converseVoiceTurn, mergeAnswerAndNextPrompt } = require('./_lib/ai-voice-brain');
const {
  getTwilioConfig,
  gatherTwiml,
  hangupTwiml,
  sendTwiml,
} = require('./_lib/twilio');
const {
  confirmContactByChannel,
  getRecentDonationHistory,
  clearMistakenDonationHistory,
  recordConfirmedPriorDonationDate,
  maybeEscalateNextWave,
} = require('./donor-dispatch');

const PRIOR_NOT_DONATED_RE =
  /(?:\b(?:didn'?t\s+donate|did\s+not\s+donate|not\s+donat(?:e|ed)|never\s+donated|by\s+mistake|mistake|mistakenly|accident|accidentally|was\s+testing|just\s+test(?:ing)?|for\s+testing|only\s+test)\b|नहीं\s*(?:दिया|किया)|गलती\s*से|टेस्ट|చేయలేదు|ఇవ్వలేదు|పొరపాటు|టెస్ట్)/i;
const PRIOR_YES_DONATED_RE =
  /(?:\b(?:yes\s*,?\s*i\s+donated|actually\s+donated|already\s+donated|did\s+donate)\b|रक्तदान\s*किया|రక్తదానం\s*చేశాను)/i;

const PRIOR_CHECK_HINTS =
  'yes I donated, no I didn\'t donate, by mistake, testing, నేను చేయలేదు, పొరపాటు, అవును చేశాను, हाँ किया था, नहीं किया, गलती से';

const OFFER_HINTS =
  'yes, yes I can donate, I can donate, sure, okay, no, busy, అవును, ఎస్, యెస్, ఎస్సై, ఎస్ ఐ కెన్ డొనేట్, ఎస్ ఐ కాన్ డొనేట్, నేను ఇస్తాను, కాదు, లేదు, हाँ, मैं दे सकता हूँ, नहीं';
const ELIGIBILITY_HINTS =
  'yes, yes I am fit, I am fit, healthy, no fever, no alcohol, fine, అవును, నేను సిద్ధం, బాగున్నాను, జ్వరం లేదు, ఎస్, యెస్, ఎస్సై, ఎస్ ఐ కెన్ డొనేట్, ఎస్ ఐ కాన్ డొనేట్, కాదు, లేదు, हाँ, मैं तैयार हूँ, स्वस्थ हूँ, बुखार नहीं';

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
        `/rest/v1/request_contacts?id=eq.${encodeURIComponent(contactId)}&select=status,channel_status_whatsapp,request_id&limit=1`
      );
      const currRow = cCheck.ok && cCheck.data?.[0];
      const currStatus = currRow?.status;
      if (['calling', 'contacting', 'queued'].includes(currStatus)) {
        const waFailed =
          !currRow?.channel_status_whatsapp ||
          currRow.channel_status_whatsapp === 'pending' ||
          String(currRow.channel_status_whatsapp).startsWith('failed:');
        await sbFetch(`/rest/v1/request_contacts?id=eq.${encodeURIComponent(contactId)}`, {
          method: 'PATCH',
          headers: { Prefer: 'return=minimal' },
          body: {
            channel_status_call: callStatus,
            ...(waFailed ? { status: 'no_answer' } : {}),
            updated_at: new Date().toISOString(),
          },
        }).catch(() => {});
        if (typeof maybeEscalateNextWave === 'function' && (requestId || currRow?.request_id)) {
          await maybeEscalateNextWave(requestId || currRow.request_id).catch(() => {});
        }
      }
    }
    return res.status(200).json({ ok: true });
  }

  let copy = getCopy(lang);
  if (!contactId) {
    return sendTwiml(res, hangupTwiml(copy.noInputBye, lang));
  }

  // 2. Load current contact + request + donor + call session in parallel (saves an extra RTT per turn)
  const outboundSessionKey = `out:${contactId}`;
  const [cRes, outSess] = await Promise.all([
    sbFetch(
      `/rest/v1/request_contacts?id=eq.${encodeURIComponent(contactId)}&select=*,requests(*),donors(id,first_name,full_name,blood_group,phone,last_donation_date,donations_count)&limit=1`
    ),
    getSession(outboundSessionKey),
  ]);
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
  const outSlots = { ...(outSess?.slots || {}) };
  const history = Array.isArray(outSlots.history) ? [...outSlots.history] : [];
  if (rawInput) history.push({ role: 'donor', text: rawInput });

  const advanceAfterOfferAccept = async ({ directAnswer = null, recordCallLog = false } = {}) => {
    const recent =
      typeof getRecentDonationHistory === 'function'
        ? await getRecentDonationHistory(donor, contact.id)
        : null;

    if (recent) {
      const priorPrompt = mergeAnswerAndNextPrompt(
        directAnswer,
        copy.offerPriorDonationCheck(donorName, recent.formattedDate)
      );
      await Promise.all([
        recordCallLog && callSid
          ? upsertVoiceCall({
              callSid,
              phone: donor.phone || '+910000000000',
              direction: 'outbound',
              mode: 'voice_ai',
              language: lang,
              outcome: 'in_progress',
            }).catch(() => {})
          : Promise.resolve(),
        saveSession({
          sessionKey: outboundSessionKey,
          channel: 'voice_ai',
          phone: donor.phone || '+910000000000',
          state: 'prior_check',
          slots: {
            priorDonation: recent,
            history: [...history, { role: 'priya', text: priorPrompt }].slice(-6),
          },
          language: lang,
        }),
      ]);
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${baseUrl}&step=prior_check&lang=${lang}`,
          promptText: priorPrompt,
          lang,
          timeout: 5,
          speechTimeout: '1',
          hints: PRIOR_CHECK_HINTS,
        })
      );
    }

    const safetyPrompt = mergeAnswerAndNextPrompt(directAnswer, copy.offerSafetyCheck(donorName));
    await Promise.all([
      recordCallLog && callSid
        ? upsertVoiceCall({
            callSid,
            phone: donor.phone || '+910000000000',
            direction: 'outbound',
            mode: 'voice_ai',
            language: lang,
            outcome: 'in_progress',
          }).catch(() => {})
        : Promise.resolve(),
      saveSession({
        sessionKey: outboundSessionKey,
        channel: 'voice_ai',
        phone: donor.phone || '+910000000000',
        state: 'eligibility',
        slots: {
          eligibilityClarified: false,
          history: [...history, { role: 'priya', text: safetyPrompt }].slice(-6),
        },
        language: lang,
      }),
    ]);
    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${baseUrl}&step=eligibility&lang=${lang}`,
        promptText: safetyPrompt,
        lang,
        timeout: 5,
        speechTimeout: '1',
        hints: ELIGIBILITY_HINTS,
      })
    );
  };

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
          promptText: `Namaste ${donorName}, Priya from BloodNorms. Preferred language — English, Hindi, or Telugu?`,
          lang: 'en',
          timeout: 5,
          speechTimeout: '1',
          hints: 'English, Hindi, Telugu, తెలుగు, हिन्दी, Telugu please, Hindi please, English please',
        })
      );
    }

    // Detect chosen language (and check if caller also immediately gave availability or asked a question)
    let chosenLang = parseLanguageChoice(rawInput);
    const hasQuestion = isQuestionOrConditional(rawInput);
    const wordCount = rawInput.split(/\s+/).filter(Boolean).length;
    const immediateDecision = !hasQuestion && wordCount <= 10 ? parseYesNo(rawInput) : null;
    let aiLangTurn = null;
    if (!chosenLang || hasQuestion || wordCount > 5) {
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

    if (immediateDecision === true || (!hasQuestion && aiLangTurn?.ai?.intent === 'accept')) {
      return advanceAfterOfferAccept({ directAnswer: aiLangTurn?.directAnswer, recordCallLog: true });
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
        timeout: 5,
        speechTimeout: '1',
        hints: OFFER_HINTS,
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
          timeout: 5,
          speechTimeout: '1',
          hints: OFFER_HINTS,
        })
      );
    }

    const hasQuestion = isQuestionOrConditional(rawInput);
    const wordCount = rawInput.split(/\s+/).filter(Boolean).length;
    let decision = !hasQuestion && wordCount <= 10 ? parseYesNo(rawInput) : null;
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
      return advanceAfterOfferAccept({ directAnswer: aiTurn?.directAnswer, recordCallLog: false });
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
        timeout: 5,
        speechTimeout: '1',
        hints: OFFER_HINTS,
      })
    );
  }

  // 4b. Step 1b ('prior_check') — 3-Month Prior Donation Confirmation vs Mistake / Test Override
  if (step === 'prior_check') {
    const prior =
      outSlots.priorDonation ||
      (typeof getRecentDonationHistory === 'function'
        ? await getRecentDonationHistory(donor, contact.id)
        : null);
    const dateLabel = prior?.formattedDate || 'recently';
    const eligibleLabel = prior?.eligibleDate || 'after 3 months';

    let choice = null;
    if (PRIOR_NOT_DONATED_RE.test(rawInput)) {
      choice = 'not_donated';
    } else if (PRIOR_YES_DONATED_RE.test(rawInput)) {
      choice = 'donated';
    } else {
      const yn = rawInput ? parseYesNo(rawInput) : null;
      if (yn === false) choice = 'not_donated';
      else if (yn === true) choice = 'donated';
    }

    if (choice === 'not_donated') {
      if (typeof clearMistakenDonationHistory === 'function') {
        await clearMistakenDonationHistory(donor, contact.id);
      }
      const safetyPrompt = copy.offerSafetyCheck(donorName);
      await saveSession({
        sessionKey: outboundSessionKey,
        channel: 'voice_ai',
        phone: donor.phone || '+910000000000',
        state: 'eligibility',
        slots: {
          eligibilityClarified: false,
          priorCheckCleared: true,
          history: [...history, { role: 'priya', text: safetyPrompt }].slice(-6),
        },
        language: lang,
      });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${baseUrl}&step=eligibility&lang=${lang}`,
          promptText: safetyPrompt,
          lang,
          timeout: 5,
          speechTimeout: '1',
          hints: ELIGIBILITY_HINTS,
        })
      );
    }

    if (choice === 'donated') {
      if (typeof recordConfirmedPriorDonationDate === 'function' && prior?.eventDateIso) {
        await recordConfirmedPriorDonationDate(donor.id, prior.eventDateIso);
      }
      await confirmContactByChannel({
        contactId: contact.id,
        requestId: resolvedRequestId,
        decision: 'ineligible',
        channel: 'voice',
        answers: {
          channel: 'voice_ai',
          language: lang,
          recent_donation_confirmed: true,
          prior_donation_date: prior?.eventDateIso || null,
        },
      });
      return sendTwiml(
        res,
        hangupTwiml(copy.offerPriorDonationWait(donorName, dateLabel, eligibleLabel), lang)
      );
    }

    const clarifyPriorPrompt = copy.offerPriorCheckUnclear(dateLabel);
    await saveSession({
      sessionKey: outboundSessionKey,
      channel: 'voice_ai',
      phone: donor.phone || '+910000000000',
      state: 'prior_check',
      slots: {
        priorDonation: prior || outSlots.priorDonation,
        history: [...history, { role: 'priya', text: clarifyPriorPrompt }].slice(-6),
      },
      language: lang,
    });
    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${baseUrl}&step=prior_check&lang=${lang}&retry=${retry + 1}`,
        promptText: clarifyPriorPrompt,
        lang,
        timeout: 5,
        speechTimeout: '1',
        hints: PRIOR_CHECK_HINTS,
      })
    );
  }

  // 5. Step 2 ('eligibility') — Positive Safety Confirmation (Never discard bare "No" without explicit deferral/clarification!)
  if (step === 'eligibility') {
    const hasQuestion = isQuestionOrConditional(rawInput);
    const wordCount = rawInput.split(/\s+/).filter(Boolean).length;
    const explicitDeferral = hasHealthDeferralPhrase(rawInput);
    let eligible = !hasQuestion && wordCount <= 10 ? parseYesNo(rawInput) : null;
    let aiTurn = null;
    if (eligible === null) {
      aiTurn = await converseVoiceTurn({
        mode: 'outbound_donor_safety',
        step: 'confirming_healthy_to_donate',
        lang,
        userSpeech: rawInput,
        slots: { donorName, hospital },
        history,
        contextSummary: 'Donor already offered to help; confirm ONLY immediate wellness today so we can issue their Donor Pass. If they said "No fever" / "No issues" / "ఎస్సై" / "ఎస్ ఐ కెన్ డొనేట్", set intent="accept" and health_clear=true. Set health_clear=false ONLY for an explicit fever/cold/alcohol deferral or explicit refusal.',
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
      if (confirmed?.alreadyClosed) {
        return sendTwiml(res, hangupTwiml(copy.enoughDonors(donorName), lang));
      }
      const spacedCode = String(confirmed.code || contact.donation_code || '123456')
        .split('')
        .join(' ');
      return sendTwiml(
        res,
        hangupTwiml(copy.offerConfirmed(donorName, spacedCode, hospital), lang)
      );
    }

    // Disambiguate ambiguous bare "No" / "లేదు" / "नहीं" once so "No [issues/fever]" never mis-triggers ineligible hangup
    if (eligible === false && !explicitDeferral && !outSlots.eligibilityClarified && !hasQuestion) {
      const clarifyPrompt = copy.offerSafetyClarify();
      await saveSession({
        sessionKey: outboundSessionKey,
        channel: 'voice_ai',
        phone: donor.phone || '+910000000000',
        state: 'eligibility',
        slots: {
          eligibilityClarified: true,
          history: [...history, { role: 'priya', text: clarifyPrompt }].slice(-6),
        },
        language: lang,
      });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${baseUrl}&step=eligibility&lang=${lang}&retry=${retry}`,
          promptText: clarifyPrompt,
          lang,
          timeout: 5,
          speechTimeout: '1',
          hints: ELIGIBILITY_HINTS,
        })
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
    await saveSession({ sessionKey: outboundSessionKey, channel: 'voice_ai', phone: donor.phone || '+910000000000', state: 'eligibility', slots: { eligibilityClarified: Boolean(outSlots.eligibilityClarified), history: [...history, { role: 'priya', text: nextSafetyReply }].slice(-6) }, language: lang });
    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${baseUrl}&step=eligibility&lang=${lang}&retry=${retry + 1}`,
        promptText: nextSafetyReply,
        lang,
        timeout: 5,
        speechTimeout: '1',
        hints: ELIGIBILITY_HINTS,
      })
    );
  }

  return sendTwiml(res, hangupTwiml(copy.noInputOfferEnd, lang));
};
