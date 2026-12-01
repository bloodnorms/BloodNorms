// ============================================================================
// BloodNorms | api/_lib/donor-registration.js
// Unified Multi-Channel Donor Onboarding State Machine (WhatsApp & Human Voice AI)
// Supports interactive WhatsApp flows AND conversational EN / HI / TE voice calls
// ============================================================================

const { sbFetch, saveSession } = require('./supabase');
const { toE164, toWhatsAppDigits, last10 } = require('./phone');
const { resolveLocation } = require('./geo');
const {
  parseBloodGroup,
  parseYesNo,
  parseNumber,
  parseGender,
  cleanSpokenName,
  isQuestionOrConditional,
} = require('./ai-parser');
const {
  getCopy,
  converseVoiceTurn,
  mergeAnswerAndNextPrompt,
  localizeVoiceAnnouncement,
} = require('./ai-voice-brain');
const { sendWhatsAppMessage } = require('../whatsapp-sender');

function voiceHintsForDonorState(state) {
  switch (state) {
    case 'donor_consents':
    case 'donor_platelets':
    case 'donor_health':
      return 'yes, agree, healthy, fit, all clear, no, not well, అవును, కాదు, బాగున్నాను, हाँ, नहीं, स्वस्थ';
    case 'donor_gender':
      return 'male, female, other, man, woman, పురుషుడు, మహిళ, पुरुष, महिला';
    case 'donor_blood_group':
      return 'O positive, O negative, A positive, A negative, B positive, B negative, AB positive, AB negative';
    case 'donor_city':
      return 'Hyderabad, Visakhapatnam, Vizag, Vijayawada, Rajahmundry, Bengaluru, Chennai, Mumbai, Delhi, pincode';
    case 'donor_radius':
      return '3, 5, 10, 25, 50, 100, kilometers, km';
    default:
      return '';
  }
}

const BLOOD_GROUPS = ['O+', 'O-', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-'];
const TRAVEL_OPTIONS = [3, 5, 10, 25, 50, 100];

const HEALTH_ITEMS = [
  { id: 'fever_infection', label: 'Fever, cold, antibiotics, or viral illness (jaundice/malaria/dengue)', femaleOnly: false },
  { id: 'surgery_tattoo', label: 'Major surgery, dental extraction, or tattoo/piercing (past 6 months)', femaleOnly: false },
  { id: 'alcohol_chronic', label: 'Alcohol in past 24 hrs, or heart/epilepsy/bleeding disorder', femaleOnly: false },
  { id: 'pregnancy_nursing', label: 'Currently pregnant or breastfeeding an infant', femaleOnly: true },
];

function getHealthQuestionsForGender(gender) {
  const isFemale = String(gender || '').toLowerCase() === 'female';
  return HEALTH_ITEMS.filter((item) => !item.femaleOnly || isFemale).map((item) => item.label);
}

const CONSENT_SUMMARY_WA =
  `📜 *Step 2 of 7: Donor Charter & Ethics (6 Terms)*\n━━━━━━━━━━━━━━━━━━━━\n` +
  `1. *Emergency Triage:* Receive urgent blood alerts via WhatsApp & Phone Call.\n` +
  `2. *Privacy Shield:* Your number stays private until you accept a request.\n` +
  `3. *100% Free & Voluntary:* Zero money or commercial use.\n` +
  `4. *Clinical Check:* Hospital medical officer checks fitness before donation.\n` +
  `5. *Age & Weight:* Age 18–65 yrs and Weight at least 45 kg.\n` +
  `6. *DPDP Act 2023:* Pause alerts or delete your data anytime.\n\n` +
  `Do you agree to all 6 Donor Charter terms?`;

/**
 * Starts donor registration on either WhatsApp or natural Voice AI.
 */
async function startDonorRegistration({ sessionKey, channel, phone, lang = 'en' }) {
  const phoneE164 = toE164(phone);
  const copy = getCopy(lang);
  const baseSlots = {
    role: 'become_donor',
    phone: phoneE164,
    registered_via: channel === 'whatsapp' ? 'whatsapp' : 'voice',
  };

  if (channel === 'whatsapp') {
    await saveSession({
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'donor_email',
      slots: baseSlots,
      language: lang,
    });
    return {
      text:
        `🤝 *Welcome, Lifesaver!* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
        `We'll register your WhatsApp number *${phoneE164}* for both *WhatsApp alerts & instant phone calls*.\n\n` +
        `*Step 1 of 7 — Email (Optional):*\n` +
        `Reply with your email for digital donor certificates, or tap *Skip* below:`,
      buttons: [{ id: 'btn_donor_skip_email', title: '⏭️ Skip Email' }],
      nextState: 'donor_email',
    };
  }

  await saveSession({
    sessionKey,
    channel: 'voice_ai',
    phone: phoneE164,
    state: 'donor_consents',
    slots: { ...baseSlots, whatsapp_same_number: true },
    language: lang,
  });
  return {
    voicePrompt: copy.askConsent,
    hints: voiceHintsForDonorState('donor_consents'),
    speechTimeout: '1',
    lang,
    nextState: 'donor_consents',
  };
}

function buildHealthCheckPrompt(gender, isVoice, lang = 'en') {
  const copy = getCopy(lang);
  if (isVoice) {
    return copy.askHealth(gender);
  }
  const questions = getHealthQuestionsForGender(gender);
  const lines = questions.map((q, i) => `${i + 1}. ${q}`).join('\n');
  return {
    text:
      `🩺 *Step 6 of 7 — Quick Safety Check*\n━━━━━━━━━━━━━━━━━━━━\n` +
      `Please confirm you are *free from* these right now:\n\n${lines}\n\n` +
      `Tap *All Clear — I'm Fit* if none apply:`,
    buttons: [
      { id: 'btn_health_clear', title: "✅ All Clear — I'm Fit" },
      { id: 'btn_health_issue', title: '⚠️ Yes, One Applies' },
    ],
  };
}

/**
 * Persists complete donor registration (matching an existing donor by phone or inserting new).
 */
async function persistDonorProfile(slots) {
  const phoneE164 = toE164(slots.phone);
  const waDigits = toWhatsAppDigits(slots.phone);
  const fullName = String(slots.full_name || 'Volunteer Donor').trim();
  const firstName = fullName.split(/\s+/)[0] || 'Donor';
  const age = Math.min(65, Math.max(18, Number(slots.age) || 25));
  const dobYear = new Date().getFullYear() - age;
  const dob = `${dobYear}-01-15`;
  const weightKg = Number(slots.weight_kg) || 60;
  const healthClear = slots.health_clear !== false;
  const travelKm = TRAVEL_OPTIONS.includes(Number(slots.travel_radius_km))
    ? Number(slots.travel_radius_km)
    : 10;

  const locQuery = [slots.area, slots.city].filter(Boolean).join(', ');
  const resolvedLoc = slots.location?.lat
    ? slots.location
    : await resolveLocation(null, locQuery);

  if (!resolvedLoc?.resolved || !Number.isFinite(Number(resolvedLoc.lat))) {
    throw new Error('Could not resolve donor city/area coordinates.');
  }

  const donorPayload = {
    full_name: fullName,
    first_name: firstName,
    phone: phoneE164,
    phone_verified_at: new Date().toISOString(),
    whatsapp_number: waDigits,
    email: slots.email || null,
    dob,
    gender: slots.gender || 'male',
    weight_kg: weightKg,
    blood_group: slots.blood_group || 'O+',
    platelets_ok: Boolean(slots.platelets_ok),
    health_clear: healthClear,
    health_answers: slots.health_answers || {},
    consents_accepted: true,
    consents_json: {
      charter_6_points: true,
      accepted_at: new Date().toISOString(),
      channel: slots.registered_via || 'whatsapp',
    },
    city: slots.city || resolvedLoc.city || 'India',
    area: slots.area || resolvedLoc.area || resolvedLoc.name || '',
    travel_radius_km: travelKm,
    max_travel_km: travelKm,
    is_away: !healthClear,
    state: healthClear ? 'active' : 'paused',
    trust_level: 2,
    registered_via: slots.registered_via || 'whatsapp',
    updated_at: new Date().toISOString(),
  };

  const tail10 = last10(phoneE164);
  let donorId = null;
  if (tail10) {
    const existing = await sbFetch(
      `/rest/v1/donors?or=(phone.ilike.*${tail10}*,whatsapp_number.ilike.*${tail10}*)&select=id&limit=1`
    );
    if (existing.ok && Array.isArray(existing.data) && existing.data.length > 0) {
      donorId = existing.data[0].id;
    }
  }

  if (donorId) {
    await sbFetch(`/rest/v1/donors?id=eq.${donorId}`, {
      method: 'PATCH',
      headers: { Prefer: 'return=minimal' },
      body: donorPayload,
    });
  } else {
    const inserted = await sbFetch('/rest/v1/donors', {
      method: 'POST',
      headers: { Prefer: 'return=representation' },
      body: donorPayload,
    });
    if (inserted.ok && Array.isArray(inserted.data) && inserted.data.length > 0) {
      donorId = inserted.data[0].id;
    }
  }

  if (donorId) {
    await sbFetch('/rest/v1/donor_location?on_conflict=donor_id', {
      method: 'POST',
      headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
      body: {
        donor_id: donorId,
        home_lat: Number(resolvedLoc.lat),
        home_lng: Number(resolvedLoc.lng),
        area: donorPayload.area,
        city: donorPayload.city,
        max_travel_km: travelKm,
      },
    });
  }

  return { donorId, ...donorPayload, lat: resolvedLoc.lat, lng: resolvedLoc.lng };
}

function parseHealthChoice(cleanText, buttonId, aiObj = null) {
  if (buttonId === 'btn_health_clear' || buttonId === 'btn_health_1_clear' || buttonId === 'btn_health_2_clear') {
    return 'clear';
  }
  if (buttonId === 'btn_health_issue' || buttonId === 'btn_health_1_yes' || buttonId === 'btn_health_2_yes') {
    return 'issue';
  }
  const original = String(cleanText || '').trim();
  const s = original.toLowerCase();
  if (aiObj?.health_clear === true) return 'clear';
  if (aiObj?.health_clear === false) return 'issue';
  if (
    s === '1' ||
    /\b(fit|clear|all clear|free from|i am fit|im fit|healthy|fine|good|no issues|none|nothing|never|ok|okay|yes|yeah|haan|ha|avunu|kadu|ledu|emi ledu|nahi|nahin|bilkul theek|sab theek)\b/i.test(s) &&
      !/\b(have fever|got fever|took alcohol|pregnant|antibiotic|malaria|dengue|jaundice|surgery|tattoo)\b/i.test(s) ||
    /^(నెవర్|లేదు|లేవు|ఏమీ లేవు|బాగున్నాను|ఫిట్|అవును|నహి|नहीं|कुछ नहीं|ठीक हूँ|स्वस्थ हूँ|हाँ)/.test(original)
  ) {
    // Wait: guard against saying "no I am NOT fit" or "yes I have fever"
    if (/\b(not fit|not healthy|not fine|have a|got a)\b/i.test(s)) return 'issue';
    return 'clear';
  }
  if (
    s === '2' ||
    /\b(fever|cold|cough|jaundice|malaria|dengue|surgery|tattoo|alcohol|pregnant|breastfeed|medicine|antibiotic|vaccine|undi)\b/i.test(s) ||
    /^(ఉంది|జ్వరం|बुखार|हाँ मुझे)/.test(original)
  ) {
    return 'issue';
  }
  return null;
}

/**
 * Determines the next missing onboarding state in voice mode so multi-slot natural speech skips smoothly ahead.
 */
function resolveNextVoiceDonorState(slots) {
  if (!slots.full_name) return 'donor_name';
  if (!slots.age) return 'donor_age';
  if (!slots.gender) return 'donor_gender';
  if (!slots.weight_kg) return 'donor_weight';
  if (!slots.blood_group) return 'donor_blood_group';
  if (slots.platelets_ok === undefined || slots.platelets_ok === null) return 'donor_platelets';
  if (slots.health_clear === undefined || slots.health_clear === null) return 'donor_health';
  if (!slots.location?.lat) return 'donor_city';
  if (!slots.travel_radius_km) return 'donor_radius';
  return 'donor_completed';
}

function defaultVoiceQuestionForState(nextState, slots, lang) {
  const copy = getCopy(lang);
  switch (nextState) {
    case 'donor_name':
      return copy.askName;
    case 'donor_age':
      return copy.askAge(slots.full_name || 'friend');
    case 'donor_gender':
      return copy.askGender;
    case 'donor_weight':
      return copy.askWeight;
    case 'donor_blood_group':
      return copy.askBloodGroup;
    case 'donor_platelets':
      return copy.askPlatelets(slots.blood_group || '');
    case 'donor_health':
      return copy.askHealth(slots.gender);
    case 'donor_city':
      return copy.askLocation;
    case 'donor_radius':
      return copy.askRadius(slots.area || slots.city || '', slots.city || 'India');
    default:
      return copy.askName;
  }
}

/**
 * Processes one turn of Donor Onboarding on either WhatsApp interactive OR Natural Human Voice AI.
 */
async function handleDonorRegistrationTurn({
  session,
  sessionKey,
  channel,
  phone,
  text = '',
  buttonId = '',
  locationObj = null,
}) {
  const isVoice = channel !== 'whatsapp';
  const slots = { ...(session?.slots || {}) };
  const state = session?.state || 'donor_email';
  const cleanText = String(text || '').trim();
  let lang = session?.language || 'en';
  let copy = getCopy(lang);

  const save = (nextState, nextSlots = slots) =>
    saveSession({
      sessionKey,
      channel: isVoice ? 'voice_ai' : 'whatsapp',
      phone,
      state: nextState,
      slots: nextSlots,
      language: lang,
    });

  const wordCount = cleanText.split(/\s+/).filter(Boolean).length;
  const askedQuestion = isQuestionOrConditional(cleanText);
  const hasQuickAnswer =
    !askedQuestion &&
    wordCount <= 3 &&
    ((state === 'donor_consents' && parseYesNo(cleanText) !== null) ||
      (state === 'donor_age' && parseNumber(cleanText) !== null) ||
      (state === 'donor_gender' && parseGender(cleanText) !== null) ||
      (state === 'donor_weight' && parseNumber(cleanText) !== null) ||
      (state === 'donor_blood_group' && parseBloodGroup(cleanText, false) !== null) ||
      (state === 'donor_platelets' && parseYesNo(cleanText) !== null) ||
      ((state === 'donor_health' || state === 'donor_health_1' || state === 'donor_health_2') &&
        parseHealthChoice(cleanText, buttonId) !== null) ||
      (state === 'donor_radius' && parseNumber(cleanText) !== null));

  let aiRes = null;
  if (isVoice && cleanText && (!hasQuickAnswer || askedQuestion || wordCount >= 3)) {
    aiRes = await converseVoiceTurn({
      mode: 'donor_onboarding',
      step: state,
      lang,
      userSpeech: cleanText,
      slots,
      history: slots.history,
      contextSummary: 'Extract every explicit field stated (name, age, gender, weight, blood_group, platelets_ok, health_clear, location_text, travel_radius_km). Allow updates when correction=true. Never ask males pregnancy questions. Put direct 1-sentence answers to caller questions in direct_answer.',
      defaultReply: '',
    });
    const ai = aiRes?.ai;
    if (ai) {
      const allowUpdate = ai.correction === true;
      if (ai.lang && ['en', 'hi', 'te'].includes(ai.lang)) {
        lang = ai.lang;
        copy = getCopy(lang);
      }
      if (ai.full_name && (allowUpdate || !slots.full_name) && (state === 'donor_name' || wordCount >= 4)) {
        const cleaned = cleanSpokenName(ai.full_name);
        if (cleaned.length >= 2) slots.full_name = cleaned;
      }
      if (Number(ai.age) >= 18 && Number(ai.age) <= 65 && (allowUpdate || !slots.age)) {
        slots.age = Math.round(Number(ai.age));
      }
      if (ai.gender && ['male', 'female', 'other'].includes(ai.gender) && (allowUpdate || !slots.gender)) {
        slots.gender = ai.gender;
      }
      if (Number(ai.weight_kg) >= 45 && Number(ai.weight_kg) <= 220 && (allowUpdate || !slots.weight_kg) && (state === 'donor_weight' || /\b(kg|kilo|weight|वजन|బరువు)\b/i.test(cleanText))) {
        slots.weight_kg = Number(ai.weight_kg);
      }
      if (ai.blood_group && BLOOD_GROUPS.includes(ai.blood_group) && (allowUpdate || !slots.blood_group)) {
        slots.blood_group = ai.blood_group;
      }
      if (typeof ai.platelets_ok === 'boolean' && (state === 'donor_platelets' || /platelet|ప్లేట్|प्लेटलेट/i.test(cleanText))) {
        slots.platelets_ok = ai.platelets_ok;
      }
      if (ai.location_text && (allowUpdate || !slots.location?.lat)) {
        const earlyLoc = await resolveLocation(null, ai.location_text);
        if (earlyLoc.resolved && earlyLoc.lat) {
          slots.location = earlyLoc;
          slots.city = earlyLoc.city || earlyLoc.name;
          slots.area = earlyLoc.area || ai.location_text || earlyLoc.city;
        }
      }
      if (Number(ai.travel_radius_km) > 0 && (allowUpdate || !slots.travel_radius_km) && /\b(km|kilometer|kilometre|కిలోమీటర్|किलोमीटर)\b/i.test(cleanText)) {
        slots.travel_radius_km = Number(ai.travel_radius_km);
      }
    }
  }

  const finishVoiceDonorRegistration = async () => {
    const saved = await persistDonorProfile(slots);
    await save('donor_completed', { ...slots, donor_id: saved.donorId });

    const statusLine = saved.health_clear
      ? '🟢 *Status: ACTIVE* — Ready for live emergency alerts!'
      : '⏸️ *Status: PAUSED (Health Hold)* — You can reactivate once fit.';

    const waSuccessCard =
      `🎉 *DONOR REGISTRATION COMPLETE!* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
      `Welcome to BloodNorms, *${saved.full_name}*!\n\n` +
      `• 🩸 *Blood Group:* *${saved.blood_group}*${saved.platelets_ok ? ' (+ Platelets)' : ''}\n` +
      `• 📍 *Area:* ${saved.area}, ${saved.city}\n` +
      `• 🚗 *Travel Radius:* ${saved.travel_radius_km} KM\n` +
      `• ${statusLine}\n\n` +
      `You will receive emergency alerts via both *WhatsApp & Phone Call* whenever a nearby patient needs you.\n\n` +
      `📱 *Manage Donor Profile:* https://bloodnorms.vercel.app/#/donor?donorId=${encodeURIComponent(saved.donorId || '')}`;

    sendWhatsAppMessage(toWhatsAppDigits(phone), { text: waSuccessCard }).catch(() => {});
    const spokenStatus = saved.health_clear
      ? 'Your profile is now active for emergency alerts.'
      : 'Your profile is saved with a temporary health pause until cleared.';
    const englishFinale =
      `Congratulations ${saved.full_name}! You are now registered as a BloodNorms ${saved.blood_group} donor in ${saved.area}, ${saved.city} within ${saved.travel_radius_km} kilometers. ${spokenStatus} We have sent your digital donor card to your WhatsApp right now. Thank you for saving lives!`;
    const finalSpeech = await localizeVoiceAnnouncement(englishFinale, lang);
    return {
      hangup: true,
      voicePrompt: mergeAnswerAndNextPrompt(aiRes?.directAnswer, finalSpeech),
      lang,
    };
  };

  const buildVoiceNext = async (nextState) => {
    if (nextState === 'donor_completed') {
      return finishVoiceDonorRegistration();
    }
    const prompt = mergeAnswerAndNextPrompt(
      aiRes?.directAnswer,
      defaultVoiceQuestionForState(nextState, slots, lang)
    );
    slots.history = [...(Array.isArray(slots.history) ? slots.history : []), { role: 'priya', text: prompt }].slice(-6);
    await saveSession({
      sessionKey,
      channel: 'voice_ai',
      phone,
      state: nextState,
      slots,
      language: lang,
    });
    return {
      voicePrompt: prompt,
      hints: voiceHintsForDonorState(nextState),
      speechTimeout: nextState === 'donor_name' || nextState === 'donor_city' ? 'auto' : '1',
      lang,
    };
  };

  // 1. Optional Email (WhatsApp only)
  if (state === 'donor_email') {
    if (buttonId === 'btn_donor_skip_email' || /^(0|skip|no|none)$/i.test(cleanText)) {
      slots.email = null;
    } else if (/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(cleanText)) {
      slots.email = cleanText.toLowerCase();
    } else {
      return {
        text: 'Please enter a valid email address (e.g. name@gmail.com) or tap *Skip Email*:',
        buttons: [{ id: 'btn_donor_skip_email', title: '⏭️ Skip Email' }],
      };
    }

    await save('donor_consents');
    return {
      text: CONSENT_SUMMARY_WA,
      buttons: [
        { id: 'btn_consent_agree', title: '✅ Agree All (6/6)' },
        { id: 'btn_consent_cancel', title: '❌ Cancel' },
      ],
    };
  }

  // 2. 6-Point Charter Consents
  if (state === 'donor_consents') {
    const agreed =
      buttonId === 'btn_consent_agree' ||
      aiRes?.ai?.agree === true ||
      aiRes?.ai?.intent === 'accept' ||
      parseYesNo(cleanText) === true;
    const declined =
      buttonId === 'btn_consent_cancel' ||
      aiRes?.ai?.agree === false ||
      aiRes?.ai?.intent === 'decline' ||
      parseYesNo(cleanText) === false;

    if (declined) {
      await save('cancelled', slots);
      if (isVoice) {
        return {
          hangup: true,
          voicePrompt: aiRes?.directAnswer || copy.consentCancelled,
        };
      }
      return { text: 'Registration cancelled under DPDP Act 2023. Reply *Hi* anytime if you would like to join later!' };
    }
    if (!agreed) {
      if (isVoice) {
        const prompt = aiRes?.reply || copy.askConsent;
        slots.history = [...(Array.isArray(slots.history) ? slots.history : []), { role: 'priya', text: prompt }].slice(-6);
        await save('donor_consents');
        return { voicePrompt: prompt, hints: voiceHintsForDonorState('donor_consents'), speechTimeout: '1', lang };
      }
      return {
        text: 'Please tap *Agree All* to continue registering as a BloodNorms volunteer donor:',
        buttons: [
          { id: 'btn_consent_agree', title: '✅ Agree All (6/6)' },
          { id: 'btn_consent_cancel', title: '❌ Cancel' },
        ],
      };
    }

    if (isVoice) {
      return buildVoiceNext(resolveNextVoiceDonorState(slots));
    }
    await save('donor_name');
    return {
      text: `👤 *Step 3 of 7 — Full Name*\n━━━━━━━━━━━━━━━━━━━━\nPlease type your *Full Name* (as on your ID):`,
    };
  }

  // 3. Full Name
  if (state === 'donor_name') {
    const directClean = askedQuestion ? '' : cleanSpokenName(cleanText);
    const aiName = aiRes?.ai?.full_name ? cleanSpokenName(aiRes.ai.full_name) : '';
    const name =
      directClean.length >= aiName.length && directClean.length >= 2 && directClean.length <= 45
        ? directClean
        : (aiName || slots.full_name || directClean);
    if (!name || name.length < 2) {
      const p = aiRes?.reply || copy.askName;
      if (isVoice) {
        slots.history = [...(Array.isArray(slots.history) ? slots.history : []), { role: 'priya', text: p }].slice(-6);
        await save('donor_name');
      }
      return isVoice
        ? { voicePrompt: p, lang }
        : { text: 'Please enter your full name (at least 2 characters):' };
    }
    slots.full_name = name;
    if (isVoice) {
      return buildVoiceNext(resolveNextVoiceDonorState(slots));
    }
    await save('donor_age');
    return {
      text: `Nice to meet you, *${name}*! 🙏\n\nWhat is your *Age* in years? *(Must be between 18 and 65)*`,
    };
  }

  // 4. Age (18–65 Rule BR-01)
  if (state === 'donor_age') {
    const rawAge = aiRes?.ai?.age ?? parseNumber(cleanText);
    const age = (rawAge ? Number(rawAge) : null) || slots.age;
    if (!age || age < 18 || age > 65) {
      if (rawAge && (Number(rawAge) < 18 || Number(rawAge) > 65)) {
        await save('ineligible_age');
        return isVoice
          ? { hangup: true, voicePrompt: copy.ageIneligible(slots.full_name || 'friend'), lang }
          : { text: `🙏 ${copy.ageIneligible(slots.full_name || 'friend')}` };
      }
      if (isVoice) {
        const p = aiRes?.reply || copy.askAge(slots.full_name || 'friend');
        slots.history = [...(Array.isArray(slots.history) ? slots.history : []), { role: 'priya', text: p }].slice(-6);
        await save('donor_age');
        return { voicePrompt: p, speechTimeout: '1', lang };
      }
      return { text: 'Please reply with your valid age in years (18–65), e.g. *26*:' };
    }
    slots.age = Math.round(age);
    if (isVoice) {
      return buildVoiceNext(resolveNextVoiceDonorState(slots));
    }
    await save('donor_gender');
    return {
      text: `Please select your *Gender*:`,
      buttons: [
        { id: 'btn_gender_male', title: 'Male' },
        { id: 'btn_gender_female', title: 'Female' },
        { id: 'btn_gender_other', title: 'Other' },
      ],
    };
  }

  // 5. Gender
  if (state === 'donor_gender') {
    const g = aiRes?.ai?.gender || parseGender(buttonId || cleanText) || slots.gender;
    if (!g) {
      if (isVoice) {
        const p = aiRes?.reply || copy.askGender;
        slots.history = [...(Array.isArray(slots.history) ? slots.history : []), { role: 'priya', text: p }].slice(-6);
        await save('donor_gender');
        return { voicePrompt: p, hints: voiceHintsForDonorState('donor_gender'), speechTimeout: '1', lang };
      }
      return {
        text: 'Please choose your gender:',
        buttons: [
          { id: 'btn_gender_male', title: 'Male' },
          { id: 'btn_gender_female', title: 'Female' },
          { id: 'btn_gender_other', title: 'Other' },
        ],
      };
    }
    slots.gender = g;
    if (isVoice) {
      return buildVoiceNext(resolveNextVoiceDonorState(slots));
    }
    await save('donor_weight');
    return {
      text: `⚖️ *Body Weight (in kg)*\n━━━━━━━━━━━━━━━━━━━━\nDonors must weigh at least *45 kg* (Rule BR-01).\nPlease type your weight in kg *(e.g. 65)*:`,
    };
  }

  // 6. Weight (>= 45 kg Rule BR-01)
  if (state === 'donor_weight') {
    const rawW = aiRes?.ai?.weight_kg ?? parseNumber(cleanText);
    const w = (rawW ? Number(rawW) : null) || slots.weight_kg;
    if (!w || w < 20 || w > 250) {
      if (isVoice) {
        const p = aiRes?.reply || copy.askWeight;
        slots.history = [...(Array.isArray(slots.history) ? slots.history : []), { role: 'priya', text: p }].slice(-6);
        await save('donor_weight');
        return { voicePrompt: p, speechTimeout: '1', lang };
      }
      return { text: 'Please enter a valid body weight in kg (e.g. *65*):' };
    }
    if (w < 45) {
      await save('ineligible_weight');
      return isVoice
        ? { hangup: true, voicePrompt: copy.weightIneligible, lang }
        : { text: `🙏 ${copy.weightIneligible}` };
    }
    slots.weight_kg = w;
    if (isVoice) {
      return buildVoiceNext(resolveNextVoiceDonorState(slots));
    }
    await save('donor_blood_group');
    return {
      text: `🩸 *Step 4 of 7 — Blood Group*\n━━━━━━━━━━━━━━━━━━━━\nPlease select your *Blood Group* from the list or reply directly (e.g. *O+*, *B+*):`,
      listTitle: 'Select Blood Group',
      listItems: BLOOD_GROUPS.map((bg) => ({
        id: `btn_donor_bg_${bg}`,
        title: bg,
        description: `Blood Group ${bg}`,
      })),
    };
  }

  // 7. Blood Group
  if (state === 'donor_blood_group') {
    const rawBg = buttonId.startsWith('btn_donor_bg_')
      ? buttonId.replace('btn_donor_bg_', '')
      : cleanText;
    const bg = aiRes?.ai?.blood_group || parseBloodGroup(rawBg, false) || slots.blood_group;
    if (!bg) {
      if (isVoice) {
        const p = aiRes?.reply || copy.askBloodGroup;
        slots.history = [...(Array.isArray(slots.history) ? slots.history : []), { role: 'priya', text: p }].slice(-6);
        await save('donor_blood_group');
        return { voicePrompt: p, hints: voiceHintsForDonorState('donor_blood_group'), speechTimeout: '1', lang };
      }
      return {
        text: 'Please choose your exact Blood Group:',
        listTitle: 'Select Blood Group',
        listItems: BLOOD_GROUPS.map((g) => ({ id: `btn_donor_bg_${g}`, title: g })),
      };
    }
    slots.blood_group = bg;
    if (isVoice) {
      return buildVoiceNext(resolveNextVoiceDonorState(slots));
    }
    await save('donor_platelets');
    return {
      text: `Got it — *${bg}*! 🩸\n\n*Step 5 of 7 — Platelets Opt-In:*\nAre you willing to donate *Platelets (Apheresis)* when critical patients need them?`,
      buttons: [
        { id: 'btn_platelets_yes', title: '✅ Yes, Willing' },
        { id: 'btn_platelets_no', title: '❌ Whole Blood Only' },
      ],
    };
  }

  // 8. Platelets Willingness
  if (state === 'donor_platelets') {
    let choice = null;
    if (buttonId === 'btn_platelets_yes') choice = true;
    else if (buttonId === 'btn_platelets_no') choice = false;
    else if (typeof aiRes?.ai?.platelets_ok === 'boolean') choice = aiRes.ai.platelets_ok;
    else if (typeof aiRes?.ai?.agree === 'boolean') choice = aiRes.ai.agree;
    else choice = parseYesNo(cleanText);

    if (choice === null) {
      if (isVoice) {
        const p = aiRes?.reply || copy.askPlatelets(slots.blood_group || '');
        slots.history = [...(Array.isArray(slots.history) ? slots.history : []), { role: 'priya', text: p }].slice(-6);
        await save('donor_platelets');
        return { voicePrompt: p, hints: voiceHintsForDonorState('donor_platelets'), speechTimeout: '1', lang };
      }
      return {
        text: 'Please tap Yes or No for platelet donations:',
        buttons: [
          { id: 'btn_platelets_yes', title: '✅ Yes, Willing' },
          { id: 'btn_platelets_no', title: '❌ Whole Blood Only' },
        ],
      };
    }
    slots.platelets_ok = choice;
    slots.health_answers = slots.health_answers || {};
    if (isVoice) {
      return buildVoiceNext(resolveNextVoiceDonorState(slots));
    }
    await save('donor_health');
    return buildHealthCheckPrompt(slots.gender, false, lang);
  }

  // 9. Unified Gender-Aware Health Quick-Check (Single Step!)
  if (state === 'donor_health' || state === 'donor_health_1' || state === 'donor_health_2') {
    const choice = askedQuestion ? null : parseHealthChoice(cleanText, buttonId, aiRes?.ai);
    if (!choice) {
      if (isVoice) {
        const p = aiRes?.reply || copy.askHealth(slots.gender);
        slots.history = [...(Array.isArray(slots.history) ? slots.history : []), { role: 'priya', text: p }].slice(-6);
        await save('donor_health');
        return { voicePrompt: p, hints: voiceHintsForDonorState('donor_health'), speechTimeout: '1', lang };
      }
      return buildHealthCheckPrompt(slots.gender, false, lang);
    }

    const isClear = choice === 'clear';
    slots.health_answers = {
      ...(slots.health_answers || {}),
      quick_check_clear: isClear,
      gender_screened: slots.gender || 'male',
    };
    slots.health_clear = isClear;

    if (isVoice) {
      const next = resolveNextVoiceDonorState(slots);
      if (next === 'donor_completed') {
        return finishVoiceDonorRegistration();
      }
      const q = mergeAnswerAndNextPrompt(
        aiRes?.directAnswer,
        isClear ? defaultVoiceQuestionForState(next, slots, lang) : `${copy.healthPauseNote} ${defaultVoiceQuestionForState(next, slots, lang)}`
      );
      slots.history = [...(Array.isArray(slots.history) ? slots.history : []), { role: 'priya', text: q }].slice(-6);
      await save(next);
      return { voicePrompt: q, hints: voiceHintsForDonorState(next), speechTimeout: next === 'donor_city' ? 'auto' : '1', lang };
    }
    await save('donor_city');
    return {
      text:
        `📍 *Step 7 of 7 — City & Area*\n━━━━━━━━━━━━━━━━━━━━\n` +
        `Please send your *📍 WhatsApp Location Pin* (📎 → Location) OR type your *City, Area, or 6-digit Pincode* *(e.g. Vizag MVP Colony or 500081)*:`,
    };
  }

  // 11. City & Area (or WhatsApp GPS Pin)
  if (state === 'donor_city') {
    const locQuery = aiRes?.ai?.location_text || (askedQuestion ? '' : cleanText);
    const loc = locQuery || locationObj ? await resolveLocation(locationObj, locQuery) : { resolved: false };
    if (!loc.resolved || !loc.lat) {
      const p = mergeAnswerAndNextPrompt(aiRes?.directAnswer, copy.locationUnclear);
      if (isVoice) {
        slots.history = [...(Array.isArray(slots.history) ? slots.history : []), { role: 'priya', text: p }].slice(-6);
        await save('donor_city');
      }
      return isVoice
        ? { voicePrompt: p, hints: voiceHintsForDonorState('donor_city'), speechTimeout: 'auto', lang }
        : {
            text: 'Could not locate that exact address. Please share your *📍 WhatsApp Location Pin* (📎 → Location) or enter your *City + Area / Pincode*:',
          };
    }
    slots.location = loc;
    slots.city = loc.city || loc.name;
    slots.area = loc.area || locQuery || loc.city;

    if (isVoice) {
      return buildVoiceNext(resolveNextVoiceDonorState(slots));
    }
    await save('donor_radius');
    return {
      text: `📍 Area mapped: *${slots.area}, ${slots.city}* ✅\n\nWhat is your *Maximum Travel Radius* for emergency blood alerts?`,
      listTitle: 'Choose Travel Radius',
      listItems: TRAVEL_OPTIONS.map((km) => ({
        id: `btn_radius_${km}`,
        title: `${km} KM`,
        description: `Receive emergency requests within ${km} km`,
      })),
    };
  }

  // 12. Travel Radius -> Persist to Supabase!
  if (state === 'donor_radius') {
    let km = null;
    if (buttonId.startsWith('btn_radius_')) {
      km = Number(buttonId.replace('btn_radius_', ''));
    } else if (aiRes?.ai?.travel_radius_km) {
      km = Number(aiRes.ai.travel_radius_km);
    } else {
      km = parseNumber(cleanText);
    }

    if (!km || km < 1 || km > 200) {
      return isVoice
        ? {
            voicePrompt: mergeAnswerAndNextPrompt(
              aiRes?.directAnswer,
              copy.askRadius(slots.area || '', slots.city || 'India')
            ),
            hints: voiceHintsForDonorState('donor_radius'),
            speechTimeout: '1',
            lang,
          }
        : {
            text: 'Please choose your travel limit:',
            listTitle: 'Choose Travel Radius',
            listItems: TRAVEL_OPTIONS.map((r) => ({ id: `btn_radius_${r}`, title: `${r} KM` })),
          };
    }

    slots.travel_radius_km = TRAVEL_OPTIONS.reduce((prev, curr) =>
      Math.abs(curr - km) < Math.abs(prev - km) ? curr : prev
    );

    if (isVoice) {
      return finishVoiceDonorRegistration();
    }

    const saved = await persistDonorProfile(slots);
    await save('donor_completed', { ...slots, donor_id: saved.donorId });

    const statusLine = saved.health_clear
      ? '🟢 *Status: ACTIVE* — Ready for live emergency alerts!'
      : '⏸️ *Status: PAUSED (Health Hold)* — You can reactivate once fit.';

    const waSuccessCard =
      `🎉 *DONOR REGISTRATION COMPLETE!* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
      `Welcome to BloodNorms, *${saved.full_name}*!\n\n` +
      `• 🩸 *Blood Group:* *${saved.blood_group}*${saved.platelets_ok ? ' (+ Platelets)' : ''}\n` +
      `• 📍 *Area:* ${saved.area}, ${saved.city}\n` +
      `• 🚗 *Travel Radius:* ${saved.travel_radius_km} KM\n` +
      `• ${statusLine}\n\n` +
      `You will receive emergency alerts via both *WhatsApp & Phone Call* whenever a nearby patient needs you.\n\n` +
      `📱 *Manage Donor Profile:* https://bloodnorms.vercel.app/#/donor?donorId=${encodeURIComponent(saved.donorId || '')}`;

    return { text: waSuccessCard };
  }

  return isVoice
    ? { hangup: true, voicePrompt: copy.noInputBye }
    : { text: 'Your donor profile is already active! Reply *Hi* anytime to start a new menu.' };
}

module.exports = {
  HEALTH_ITEMS,
  getHealthQuestionsForGender,
  startDonorRegistration,
  handleDonorRegistrationTurn,
  persistDonorProfile,
};
