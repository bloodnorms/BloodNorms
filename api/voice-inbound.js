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
  parseYesNo,
  cleanSpokenName,
  isQuestionOrConditional,
} = require('./_lib/ai-parser');
const {
  getCopy,
  converseVoiceTurn,
  mergeAnswerAndNextPrompt,
  localizeVoiceAnnouncement,
} = require('./_lib/ai-voice-brain');
const { startDonorRegistration, handleDonorRegistrationTurn } = require('./_lib/donor-registration');
const {
  getTwilioConfig,
  gatherTwiml,
  hangupTwiml,
  sendTwiml,
  verifyTtsSig,
  synthesizeHumanSpeechWav,
} = require('./_lib/twilio');
const { createBloodRequest, formatLiveBanksReply } = require('./emergency-concierge');
const { sendWhatsAppMessage } = require('./whatsapp-sender');

function voiceHintsForRequestState(state) {
  switch (state) {
    case 'awaiting_role':
      return 'need blood, urgent blood, become a donor, రక్తం కావాలి, డోనర్, खून चाहिए, डोनर';
    case 'req_blood_group':
      return 'O positive, O negative, A positive, A negative, B positive, B negative, AB positive, AB negative';
    case 'req_units':
      return '1, 2, 3, 4, 5, one unit, two units, three units';
    case 'req_location':
      return 'Apollo, KIMS, hospital, Hyderabad, Visakhapatnam, Vizag, Vijayawada, Rajahmundry, Bengaluru, Chennai, Mumbai, Delhi, pincode';
    case 'req_confirm_dispatch':
      return 'yes confirm, genuine emergency, cancel, testing, stop, అవును కన్ఫర్మ్, క్యాన్సిల్, हाँ कन्फर्म, कैंसिल';
    default:
      return '';
  }
}

const VOICE_CANCEL_OR_TEST_RE =
  /\b(cancel|cancelled|stop|test|testing|tested|just\s+test|checking|just\s+checking|trial|trail|demo|mistake|prank|fake|don'?t\s+send|do\s+not\s+send|not\s+real|not\s+genuine|abort|వద్దు|క్యాన్సిల్|రద్దు|టెస్ట్|నకిలీ|टెస్ट|कैंसिल|रद्द|नहीं|मत\s+भेजो|रुको)\b/i;

async function finalizeVoiceEmergencyRequest({
  res,
  sessionKey,
  callSid,
  effectivePhone,
  slots,
  lang,
}) {
  const details = {
    name: slots.patient_name || 'Patient',
    units: slots.units || 1,
    age: 35,
    hospital: slots.location?.name || slots.hospital_raw || 'Hospital',
    reason: 'Emergency voice request',
    urgency: 'now',
  };

  const [{ created, dispatch }, nearestSpeech] = await Promise.all([
    createBloodRequest({ phone: effectivePhone, slots, details, origin: 'voice' }),
    formatLiveBanksReply({
      lat: slots.location?.lat,
      lng: slots.location?.lng,
      locName: slots.location?.name || 'your area',
      bloodGroup: slots.blood_group || 'O+',
      isVoice: true,
    }),
  ]);

  if (!created) {
    const helpline = process.env.EMERGENCY_HELPLINE_PHONE || '+919849497911';
    const errMsg = await localizeVoiceAnnouncement(
      `I am sorry — our emergency system hit a temporary error saving this request. Please message Hi on our WhatsApp number or call our helpline at ${helpline} right away.`,
      lang
    );
    return sendTwiml(res, hangupTwiml(errMsg, lang));
  }

  const reqId = created.id;
  const count = dispatch?.totalContacted || 0;

  await Promise.all([
    saveSession({
      sessionKey,
      channel: 'voice_ai',
      phone: effectivePhone,
      state: 'search_active',
      slots: { ...slots, request_id: reqId },
      requestId: created.id,
      language: lang,
    }),
    upsertVoiceCall({
      callSid,
      phone: effectivePhone,
      direction: 'inbound',
      language: lang,
      outcome: 'request_created',
      meta: { request_id: reqId, donors_contacted: count },
    }).catch(() => {}),
  ]);

  sendWhatsAppMessage(toWhatsAppDigits(effectivePhone), {
    text:
      `🚨 *VOICE EMERGENCY REQUEST LIVE!* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
      `• 🩸 *Blood Group:* *${slots.blood_group || 'O+'}* (${details.units} unit/s)\n` +
      `• 🏥 *Location:* ${details.hospital}\n` +
      `• 📲 *${count} nearby verified donor(s)* are being alerted via **WhatsApp + AI Phone Call** right now.\n\n` +
      `📱 *Live Tracking & Accepted Donors:*\n👉 https://bloodnorms.vercel.app/#/track/${reqId}`,
    buttons: [{ id: `btn_search_stop_${reqId}`, title: '🛑 Stop Searching' }],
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

function parseBody(req) {
  if (!req.body) return {};
  if (typeof req.body === 'string') {
    return Object.fromEntries(new URLSearchParams(req.body).entries());
  }
  return req.body;
}

const LANGUAGE_GREETING =
  "Hi! This is Priya from BloodNorms. Which language would you like — English, Hindi, or Telugu?";

function pushHistory(slots, role, text) {
  const clean = String(text || '').trim();
  if (!clean) return;
  slots.history = [...(Array.isArray(slots.history) ? slots.history : []), { role, text: clean }].slice(-6);
}

async function replyAlreadyRegisteredDonorVoice(res, donor, lang, directAnswer = null) {
  const dName = donor.first_name || donor.full_name || 'Friend';
  const dBg = donor.blood_group || 'blood';
  const dCity = donor.city || donor.area || 'your area';
  const msg = await localizeVoiceAnnouncement(
    `Namaste ${dName}, good news — your number is already registered in BloodNorms as a ${dBg} donor in ${dCity}. You can update your location anytime by saying Hi on WhatsApp. Take care!`,
    lang
  );
  return sendTwiml(res, hangupTwiml(mergeAnswerAndNextPrompt(directAnswer, msg), lang));
}

module.exports = async (req, res) => {
  if (req.method !== 'POST' && req.method !== 'GET') {
    return res.status(405).send('Method Not Allowed');
  }

  // Serve signed studio human TTS audio via Gemini Native TTS (<Play>)
  if (req.method === 'GET' && req.query?.tts === '1') {
    const langParam = String(req.query.lang || 'en').trim();
    const textParam = String(req.query.t || '').trim();
    const sigParam = String(req.query.sig || '').trim();
    if (!textParam || !verifyTtsSig(textParam, langParam, sigParam)) {
      return res.status(403).send('Forbidden');
    }
    const wav = await synthesizeHumanSpeechWav(textParam, langParam);
    if (!wav) {
      return res.status(503).send('TTS Unavailable');
    }
    res.setHeader('Content-Type', 'audio/wav');
    res.setHeader('Content-Length', String(wav.length));
    res.setHeader('Cache-Control', 'public, max-age=604800, s-maxage=604800');
    return res.status(200).send(wav);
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
        speechTimeout: '1',
        hints: 'English, Hindi, Telugu, speak Hindi, speak Telugu, తెలుగు, हिन्दी',
      })
    );
  }

  let state = session?.state || 'awaiting_language';
  const slots = { ...(session?.slots || {}) };
  if (rawInput) pushHistory(slots, 'caller', rawInput);

  // 3. Language Detection Turn (First natural spoken reply)
  if (state === 'awaiting_language') {
    let chosenLang = parseLanguageChoice(rawInput);
    const earlyRole = parseRole(rawInput);

    let aiRole = null;
    let aiLangTurn = null;
    const hasExtraContext = rawInput.split(/\s+/).filter(Boolean).length >= 5 || isQuestionOrConditional(rawInput);
    if (!chosenLang || (!earlyRole && hasExtraContext) || hasExtraContext) {
      aiLangTurn = await converseVoiceTurn({
        mode: 'inbound_greeting',
        step: 'choose_language',
        lang: chosenLang || 'en',
        userSpeech: rawInput,
        slots: {},
        history: slots.history,
        contextSummary: 'ONLY set role if the caller explicitly asked for blood or asked to become a donor. If they asked a question, put a short warm answer in direct_answer.',
        defaultReply: '',
      });
      if (aiLangTurn?.detectedLang) chosenLang = chosenLang || aiLangTurn.detectedLang;
      if (aiLangTurn?.ai) {
        if (aiLangTurn.ai.role && aiLangTurn.ai.role !== 'null') aiRole = aiLangTurn.ai.role;
        if (aiLangTurn.ai.blood_group) slots.blood_group = aiLangTurn.ai.blood_group;
        if (Number(aiLangTurn.ai.units) > 0) slots.units = Math.round(Number(aiLangTurn.ai.units));
        if (aiLangTurn.ai.patient_name) slots.patient_name = cleanSpokenName(aiLangTurn.ai.patient_name);
        const earlyLoc = [aiLangTurn.ai.hospital, aiLangTurn.ai.location_text].filter(Boolean).join(', ');
        if (earlyLoc) {
          const resolvedEarly = await resolveLocation(null, earlyLoc);
          if (resolvedEarly.resolved && resolvedEarly.lat) {
            slots.location = resolvedEarly;
            slots.hospital_raw = aiLangTurn.ai.hospital || earlyLoc;
          }
        }
      }
    }

    if (!chosenLang && !earlyRole && !aiRole) {
      const prompt = aiLangTurn?.reply || 'Sorry, could you tell me which language you prefer — English, Hindi, or Telugu?';
      pushHistory(slots, 'priya', prompt);
      await saveSession({ sessionKey, channel: 'voice_ai', phone: callerPhone, state: 'awaiting_language', slots, language: lang });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: prompt,
          lang: 'en',
          speechTimeout: '1',
          hints: 'English, Hindi, Telugu, తెలుగు, हिन्दी',
        })
      );
    }

    lang = chosenLang || 'en';
    copy = getCopy(lang);

    const resolvedRole = earlyRole || (aiRole === 'become_donor' || aiRole === 'need_blood' ? aiRole : null);
    if (resolvedRole === 'become_donor') {
      const [start] = await Promise.all([
        startDonorRegistration({
          sessionKey,
          channel: 'voice_ai',
          phone: callerPhone,
          lang,
        }),
        upsertVoiceCall({
          callSid,
          phone: callerPhone,
          direction: 'inbound',
          mode: 'voice_ai',
          language: lang,
          outcome: 'in_progress',
        }).catch(() => {}),
      ]);
      if (start.alreadyRegistered && start.donor) {
        return replyAlreadyRegisteredDonorVoice(res, start.donor, lang, aiLangTurn?.directAnswer);
      }
      const p = mergeAnswerAndNextPrompt(aiLangTurn?.directAnswer, start.voicePrompt);
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: selfActionUrl,
          promptText: p,
          lang,
          speechTimeout: start.speechTimeout || '1',
          hints: start.hints || '',
        })
      );
    }

    if (resolvedRole === 'need_blood') {
      slots.role = 'need_blood';
      let nextState = 'req_blood_group';
      let nextPrompt = copy.reqBloodGroup;
      if (slots.blood_group && slots.units && slots.location?.lat) {
        nextState = 'req_patient_name';
        nextPrompt = copy.reqPatientName(slots.location.name || 'your hospital');
      } else if (slots.blood_group && slots.units) {
        nextState = 'req_location';
        nextPrompt = copy.reqLocation(slots.units);
      } else if (slots.blood_group) {
        nextState = 'req_units';
        nextPrompt = copy.reqUnits(slots.blood_group);
      }
      const combined = mergeAnswerAndNextPrompt(aiLangTurn?.directAnswer, nextPrompt);
      pushHistory(slots, 'priya', combined);
      await Promise.all([
        saveSession({
          sessionKey,
          channel: 'voice_ai',
          phone: callerPhone,
          state: nextState,
          slots,
          language: lang,
        }),
        upsertVoiceCall({
          callSid,
          phone: callerPhone,
          direction: 'inbound',
          mode: 'voice_ai',
          language: lang,
          outcome: 'in_progress',
        }).catch(() => {}),
      ]);
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: selfActionUrl,
          promptText: combined,
          lang,
          speechTimeout: '1',
          hints: voiceHintsForRequestState(nextState),
        })
      );
    }

    const rolePrompt = mergeAnswerAndNextPrompt(aiLangTurn?.directAnswer, copy.askRole);
    pushHistory(slots, 'priya', rolePrompt);
    await Promise.all([
      saveSession({
        sessionKey,
        channel: 'voice_ai',
        phone: callerPhone,
        state: 'awaiting_role',
        slots,
        language: lang,
      }),
      upsertVoiceCall({
        callSid,
        phone: callerPhone,
        direction: 'inbound',
        mode: 'voice_ai',
        language: lang,
        outcome: 'in_progress',
      }).catch(() => {}),
    ]);
    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: selfActionUrl,
        promptText: rolePrompt,
        lang,
        hints: voiceHintsForRequestState('awaiting_role'),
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
      history: slots.history,
      defaultReply: copy.askRole,
    });

    if (turn?.detectedLang) {
      lang = turn.detectedLang;
      copy = getCopy(lang);
    }

    const role = parseRole(rawInput) || turn?.ai?.role;
    if (role === 'become_donor') {
      const start = await startDonorRegistration({
        sessionKey,
        channel: 'voice_ai',
        phone: callerPhone,
        lang,
      });
      if (start.alreadyRegistered && start.donor) {
        return replyAlreadyRegisteredDonorVoice(res, start.donor, lang, turn?.directAnswer);
      }
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: selfActionUrl,
          promptText: mergeAnswerAndNextPrompt(turn?.directAnswer, start.voicePrompt),
          lang,
          speechTimeout: start.speechTimeout || '1',
          hints: start.hints || '',
        })
      );
    }

    if (role === 'need_blood') {
      const ai = turn?.ai || {};
      const bg = parseBloodGroup(rawInput, false) || ai.blood_group;
      const units = ai.units ? Math.round(Number(ai.units)) : null;
      if (bg) slots.blood_group = bg;
      if (units && units >= 1 && units <= 10) slots.units = units;
      if (ai.patient_name) slots.patient_name = cleanSpokenName(ai.patient_name);
      const locCandidate = [ai.hospital, ai.location_text].filter(Boolean).join(', ');
      if (locCandidate && !slots.location?.lat) {
        const loc = await resolveLocation(null, locCandidate);
        if (loc.resolved && loc.lat) {
          slots.location = loc;
          slots.hospital_raw = ai.hospital || locCandidate;
        }
      }
      slots.role = 'need_blood';

      let nextState = 'req_blood_group';
      let prompt = copy.reqBloodGroup;
      if (slots.blood_group && slots.units && slots.location?.lat) {
        nextState = 'req_patient_name';
        prompt = copy.reqPatientName(slots.location.name || 'your hospital');
      } else if (slots.blood_group && slots.units) {
        nextState = 'req_location';
        prompt = copy.reqLocation(slots.units);
      } else if (slots.blood_group) {
        nextState = 'req_units';
        prompt = copy.reqUnits(slots.blood_group);
      }
      const combined = mergeAnswerAndNextPrompt(turn?.directAnswer, prompt);

      pushHistory(slots, 'priya', combined);
      await saveSession({
        sessionKey,
        channel: 'voice_ai',
        phone: callerPhone,
        state: nextState,
        slots,
        language: lang,
      });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: selfActionUrl,
          promptText: combined,
          lang,
          speechTimeout: '1',
          hints: voiceHintsForRequestState(nextState),
        })
      );
    }

    const fallbackPrompt = turn?.reply || copy.askRole;
    pushHistory(slots, 'priya', fallbackPrompt);
    await saveSession({ sessionKey, channel: 'voice_ai', phone: callerPhone, state: 'awaiting_role', slots, language: lang });
    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
        promptText: fallbackPrompt,
        lang,
        hints: voiceHintsForRequestState('awaiting_role'),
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
    const activeLang = turn.lang || lang;

    if (turn.hangup) {
      await upsertVoiceCall({
        callSid,
        phone: callerPhone,
        direction: 'inbound',
        language: activeLang,
        outcome: 'donor_registered',
      }).catch(() => {});
      return sendTwiml(res, hangupTwiml(turn.voicePrompt, activeLang));
    }

    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
        promptText: turn.voicePrompt,
        lang: activeLang,
        speechTimeout: turn.speechTimeout || 'auto',
        hints: turn.hints || '',
      })
    );
  }

  // 6. Need Blood Branch — Conversational Extraction with full active listening & corrections
  if (
    state === 'req_blood_group' ||
    state === 'req_units' ||
    state === 'req_location' ||
    state === 'req_patient_name' ||
    state === 'req_callback_phone'
  ) {
    const wordCount = rawInput.split(/\s+/).filter(Boolean).length;
    const askedQ = isQuestionOrConditional(rawInput);
    const quickBg = state === 'req_blood_group' && !askedQ && wordCount <= 6 ? parseBloodGroup(rawInput, false) : null;
    const quickUnits = state === 'req_units' && !askedQ && wordCount <= 6 ? parseNumber(rawInput) : null;
    const hasQuickSlot = Boolean(quickBg || (quickUnits && quickUnits >= 1 && quickUnits <= 10));

    let turn = null;
    if (!hasQuickSlot || askedQ || wordCount >= 6) {
      turn = await converseVoiceTurn({
        mode: 'emergency_blood_request',
        step: state,
        lang,
        userSpeech: rawInput,
        slots,
        history: slots.history,
        defaultReply: '',
      });
    }
    const ai = turn?.ai || {};
    if (ai.lang && ['en', 'hi', 'te'].includes(ai.lang)) {
      lang = ai.lang;
      copy = getCopy(lang);
    }

    const allowCorrection = ai.correction === true;
    if (!slots.blood_group || (allowCorrection && ai.blood_group)) {
      const parsedBg = parseBloodGroup(rawInput, false) || ai.blood_group || null;
      if (parsedBg) slots.blood_group = parsedBg;
    }
    if (!slots.units || (allowCorrection && ai.units)) {
      const u = ai.units ? Number(ai.units) : (state === 'req_units' || allowCorrection ? parseNumber(rawInput) : null);
      if (u && u >= 1 && u <= 10) slots.units = Math.round(u);
    }

    if ((state === 'req_location' || ai.hospital || ai.location_text) && (!slots.location?.lat || allowCorrection)) {
      const locCandidate = [ai.hospital, ai.location_text].filter(Boolean).join(', ') || (state === 'req_location' && !askedQ ? rawInput : '');
      if (locCandidate && locCandidate.length >= 2) {
        const loc = await resolveLocation(null, locCandidate);
        if (loc.resolved && loc.lat) {
          slots.location = loc;
          slots.hospital_raw = ai.hospital || locCandidate;
        }
      }
    }

    if ((state === 'req_patient_name' && !askedQ) || ai.patient_name) {
      const pName = cleanSpokenName(ai.patient_name || (state === 'req_patient_name' ? rawInput : ''));
      if (pName && pName.length >= 2) {
        slots.patient_name = pName;
      }
    }

    // Advance cleanly to the TRUE next missing slot; answer any caller question first without repeating already-filled slots!
    if (!slots.blood_group) {
      const p = turn?.reply || copy.reqBloodGroup;
      pushHistory(slots, 'priya', p);
      await saveSession({ sessionKey, channel: 'voice_ai', phone: callerPhone, state: 'req_blood_group', slots, language: lang });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: p,
          lang,
          speechTimeout: '1',
          hints: voiceHintsForRequestState('req_blood_group'),
        })
      );
    }

    if (!slots.units) {
      const p = state === 'req_units' && !turn?.directAnswer && turn?.reply
        ? turn.reply
        : mergeAnswerAndNextPrompt(turn?.directAnswer, copy.reqUnits(slots.blood_group));
      pushHistory(slots, 'priya', p);
      await saveSession({ sessionKey, channel: 'voice_ai', phone: callerPhone, state: 'req_units', slots, language: lang });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: p,
          lang,
          speechTimeout: '1',
          hints: voiceHintsForRequestState('req_units'),
        })
      );
    }

    if (!slots.location?.lat) {
      const fallbackLocPrompt = state === 'req_location' ? copy.reqLocationUnclear : copy.reqLocation(slots.units);
      const nextPrompt = state === 'req_location' && !turn?.directAnswer && turn?.reply
        ? turn.reply
        : mergeAnswerAndNextPrompt(turn?.directAnswer, fallbackLocPrompt);
      pushHistory(slots, 'priya', nextPrompt);
      await saveSession({ sessionKey, channel: 'voice_ai', phone: callerPhone, state: 'req_location', slots, language: lang });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: nextPrompt,
          lang,
          hints: voiceHintsForRequestState('req_location'),
        })
      );
    }

    if (!slots.patient_name) {
      const nextPrompt = state === 'req_patient_name' && !turn?.directAnswer && turn?.reply
        ? turn.reply
        : mergeAnswerAndNextPrompt(turn?.directAnswer, copy.reqPatientName(slots.location.name || 'your hospital'));
      pushHistory(slots, 'priya', nextPrompt);
      await saveSession({ sessionKey, channel: 'voice_ai', phone: callerPhone, state: 'req_patient_name', slots, language: lang });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: nextPrompt,
          lang,
        })
      );
    }

    // Withheld / blocked Caller ID protection: ask for a real 10-digit callback number before confirming dispatch
    if (state === 'req_callback_phone' && rawInput) {
      const digits = rawInput.replace(/\D/g, '');
      const mPhone = digits.match(/([6-9]\d{9})(?!\d)/);
      if (mPhone) {
        slots.callback_phone = `+91${mPhone[1]}`;
      }
    }
    const effectivePhone =
      slots.callback_phone || (callerPhone !== '+910000000000' ? callerPhone : '');
    if (!effectivePhone) {
      const cbPrompt = await localizeVoiceAnnouncement(
        'Your caller number was hidden. Please tell me your 10-digit mobile number so confirming donors can contact your family directly.',
        lang
      );
      pushHistory(slots, 'priya', cbPrompt);
      await saveSession({ sessionKey, channel: 'voice_ai', phone: callerPhone, state: 'req_callback_phone', slots, language: lang });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: cbPrompt,
          lang,
          speechTimeout: '1',
        })
      );
    }

    // All slots + phone collected -> Ask Final Genuine-Emergency Warning Gate BEFORE Alerting Live Donors!
    if (!slots.dispatch_confirmed) {
      const hospName = slots.location?.name || slots.hospital_raw || 'Hospital';
      const confirmPrompt = copy.reqConfirmDispatch(
        slots.patient_name || 'the patient',
        slots.blood_group || 'O+',
        slots.units || 1,
        hospName
      );
      pushHistory(slots, 'priya', confirmPrompt);
      await saveSession({
        sessionKey,
        channel: 'voice_ai',
        phone: callerPhone,
        state: 'req_confirm_dispatch',
        slots,
        language: lang,
      });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: confirmPrompt,
          lang,
          speechTimeout: '1',
          hints: voiceHintsForRequestState('req_confirm_dispatch'),
        })
      );
    }

    return finalizeVoiceEmergencyRequest({
      res,
      sessionKey,
      callSid,
      effectivePhone,
      slots,
      lang,
    });
  }

  // 7. Final Voice Genuine-Emergency Warning Confirmation Gate
  if (state === 'req_confirm_dispatch') {
    if (!rawInput) {
      const clarifyPrompt = copy.reqConfirmClarify();
      pushHistory(slots, 'priya', clarifyPrompt);
      await saveSession({ sessionKey, channel: 'voice_ai', phone: callerPhone, state: 'req_confirm_dispatch', slots, language: lang });
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
          promptText: clarifyPrompt,
          lang,
          speechTimeout: '1',
          hints: voiceHintsForRequestState('req_confirm_dispatch'),
        })
      );
    }

    const hasCancelWords = VOICE_CANCEL_OR_TEST_RE.test(rawInput);
    const yn = parseYesNo(rawInput);
    const explicitYes =
      !hasCancelWords &&
      (yn === true || /\b(yes|confirm|confirmed|genuine|real|proceed|send|1|అవును|కన్ఫర్మ్|हाँ|कन्फर्म)\b/i.test(rawInput));

    if (hasCancelWords || yn === false) {
      await Promise.all([
        saveSession({ sessionKey, channel: 'voice_ai', phone: callerPhone, state: 'awaiting_role', slots: {}, language: lang }),
        upsertVoiceCall({
          callSid,
          phone: callerPhone,
          direction: 'inbound',
          language: lang,
          outcome: 'cancelled_test_req',
        }).catch(() => {}),
      ]);
      return sendTwiml(res, hangupTwiml(copy.reqCancelledTest, lang));
    }

    if (explicitYes) {
      const effectivePhone =
        slots.callback_phone || (callerPhone !== '+910000000000' ? callerPhone : '');
      if (!effectivePhone) {
        const cbPrompt = await localizeVoiceAnnouncement(
          'Please tell me your 10-digit mobile number before I dispatch alerts.',
          lang
        );
        await saveSession({ sessionKey, channel: 'voice_ai', phone: callerPhone, state: 'req_callback_phone', slots, language: lang });
        return sendTwiml(res, gatherTwiml({ actionUrl: selfActionUrl, promptText: cbPrompt, lang, speechTimeout: '1' }));
      }
      slots.dispatch_confirmed = true;
      return finalizeVoiceEmergencyRequest({
        res,
        sessionKey,
        callSid,
        effectivePhone,
        slots,
        lang,
      });
    }

    const turn = await converseVoiceTurn({
      mode: 'emergency_blood_request',
      step: 'req_confirm_dispatch',
      lang,
      userSpeech: rawInput,
      slots,
      history: slots.history,
      contextSummary: 'Caller is at the final warning gate before alerting real volunteer donors. If they say they are testing or want to cancel, set intent="decline". Only set intent="accept" if they clearly confirm a real patient emergency.',
      defaultReply: copy.reqConfirmClarify(),
    });
    if (turn?.detectedLang) {
      lang = turn.detectedLang;
      copy = getCopy(lang);
    }

    if (turn?.ai?.intent === 'decline') {
      await Promise.all([
        saveSession({ sessionKey, channel: 'voice_ai', phone: callerPhone, state: 'awaiting_role', slots: {}, language: lang }),
        upsertVoiceCall({
          callSid,
          phone: callerPhone,
          direction: 'inbound',
          language: lang,
          outcome: 'cancelled_test_req',
        }).catch(() => {}),
      ]);
      return sendTwiml(res, hangupTwiml(copy.reqCancelledTest, lang));
    }

    if (turn?.ai?.intent === 'accept' && !VOICE_CANCEL_OR_TEST_RE.test(rawInput)) {
      const effectivePhone =
        slots.callback_phone || (callerPhone !== '+910000000000' ? callerPhone : '');
      slots.dispatch_confirmed = true;
      return finalizeVoiceEmergencyRequest({
        res,
        sessionKey,
        callSid,
        effectivePhone,
        slots,
        lang,
      });
    }

    const clarifyPrompt = mergeAnswerAndNextPrompt(turn?.directAnswer, copy.reqConfirmClarify());
    pushHistory(slots, 'priya', clarifyPrompt);
    await saveSession({ sessionKey, channel: 'voice_ai', phone: callerPhone, state: 'req_confirm_dispatch', slots, language: lang });
    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${selfActionUrl}?retry=${isTimeoutRedirect ? retry + 1 : 0}`,
        promptText: clarifyPrompt,
        lang,
        speechTimeout: '1',
        hints: voiceHintsForRequestState('req_confirm_dispatch'),
      })
    );
  }

  return sendTwiml(res, hangupTwiml(copy.noInputBye, lang));
};
