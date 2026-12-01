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
} = require('./ai-parser');
const {
  getCopy,
  converseVoiceTurn,
  localizeVoiceAnnouncement,
} = require('./ai-voice-brain');
const { sendWhatsAppMessage } = require('../whatsapp-sender');

const BLOOD_GROUPS = ['O+', 'O-', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-'];
const TRAVEL_OPTIONS = [3, 5, 10, 25, 50, 100];

const HEALTH_QUESTIONS = [
  'Fever, persistent cough, or active cold today',
  'Jaundice, malaria, dengue, or typhoid in the past 4 weeks',
  'Currently taking prescription antibiotics or steroids',
  'Any vaccination in the past 4 weeks',
  'Major surgery or dental extraction in the past 6 months',
  'Tattoo, body piercing, or acupuncture in the past 6 months',
  'Pregnant or currently breastfeeding an infant',
  'Alcohol consumed in the past 24 hours',
  'Chronic heart, kidney, epilepsy, or bleeding disorders',
  'Travelled to a high-risk endemic zone in the past 30 days',
];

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
    nextState: 'donor_consents',
  };
}

function buildHealthBatchPrompt(batchIndex, isVoice, lang = 'en') {
  const copy = getCopy(lang);
  if (isVoice) {
    return batchIndex === 1 ? copy.askHealth1 : copy.askHealth2;
  }
  const start = batchIndex === 1 ? 0 : 5;
  const slice = HEALTH_QUESTIONS.slice(start, start + 5);
  const lines = slice.map((q, i) => `${start + i + 1}️⃣ ${q}?`).join('\n');
  return {
    text:
      `🩺 *Step 6 of 7 — Health Quick-Check (${batchIndex}/2)*\n━━━━━━━━━━━━━━━━━━━━\n` +
      `Do *ANY* of these apply to you?\n\n${lines}\n\n` +
      `Tap *No to All* if none apply, or tap *Yes (Some Apply)*:`,
    buttons: [
      { id: `btn_health_${batchIndex}_clear`, title: '✅ No to All 5' },
      { id: `btn_health_${batchIndex}_yes`, title: '⚠️ Yes, Some Apply' },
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

function parseHealthBatchChoice(cleanText, buttonId, batchNo, aiObj = null) {
  if (buttonId === `btn_health_${batchNo}_clear`) return 'clear';
  if (buttonId === `btn_health_${batchNo}_yes`) return 'issue';
  const s = String(cleanText || '').trim().toLowerCase();
  if (
    s === '1' ||
    /\b(no|none|nothing|never|healthy|all clear|fine|good|ok|okay|nope|nah|no issues|not applying|kadu|ledu|emi ledu|nahi|nahin|bilkul theek|sab theek)\b/i.test(s) ||
    /^(నెవర్|లేదు|లేవు|ఏమీ లేవు|బాగున్నాను|నహి|नहीं|कुछ नहीं|ठीक हूँ)/.test(String(cleanText || '').trim())
  ) {
    return 'clear';
  }
  if (
    s === '2' ||
    /\b(yes|yeah|yup|some|apply|fever|cold|cough|jaundice|malaria|dengue|surgery|tattoo|alcohol|pregnant|medicine|vaccine|haan|ha|avunu|undi)\b/i.test(s) ||
    /^(అవును|ఉంది|హా|हां|हाँ)/.test(String(cleanText || '').trim())
  ) {
    return 'issue';
  }
  if (aiObj?.health_clear === true) return 'clear';
  if (aiObj?.health_clear === false) return 'issue';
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
  if (!slots.health_answers || slots.health_answers.batch1_clear === undefined) return 'donor_health_1';
  if (slots.health_answers.batch2_clear === undefined) return 'donor_health_2';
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
    case 'donor_health_1':
      return copy.askHealth1;
    case 'donor_health_2':
      return copy.askHealth2;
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
  const lang = session?.language || 'en';
  const copy = getCopy(lang);

  const save = (nextState, nextSlots = slots) =>
    saveSession({
      sessionKey,
      channel: isVoice ? 'voice_ai' : 'whatsapp',
      phone,
      state: nextState,
      slots: nextSlots,
      language: lang,
    });

  // Run AI extraction pass for free-form multi-clause speech or unrecognized phrasing
  const hasQuickAnswer =
    (state === 'donor_consents' && parseYesNo(cleanText) !== null) ||
    (state === 'donor_age' && parseNumber(cleanText) !== null) ||
    (state === 'donor_gender' && parseGender(cleanText) !== null) ||
    (state === 'donor_weight' && parseNumber(cleanText) !== null) ||
    (state === 'donor_blood_group' && parseBloodGroup(cleanText, false) !== null) ||
    (state === 'donor_platelets' && parseYesNo(cleanText) !== null) ||
    (state === 'donor_health_1' && parseHealthBatchChoice(cleanText, buttonId, 1) !== null) ||
    (state === 'donor_health_2' && parseHealthBatchChoice(cleanText, buttonId, 2) !== null) ||
    (state === 'donor_city' && cleanText.split(/\s+/).length <= 3) ||
    (state === 'donor_radius' && parseNumber(cleanText) !== null);

  let aiRes = null;
  if (isVoice && cleanText && (!hasQuickAnswer || cleanText.split(/\s+/).length >= 6)) {
    aiRes = await converseVoiceTurn({
      mode: 'donor_onboarding',
      step: state,
      lang,
      userSpeech: cleanText,
      slots,
      contextSummary: 'Only extract fields explicitly stated by the speaker; never guess gender or age from a name alone.',
      defaultReply: '',
    });
    const ai = aiRes?.ai;
    if (ai) {
      if (ai.full_name && !slots.full_name && state === 'donor_name') {
        const cleaned = cleanSpokenName(ai.full_name);
        if (cleaned.length >= 2) slots.full_name = cleaned;
      }
      if (Number(ai.age) >= 18 && Number(ai.age) <= 65 && !slots.age && (state === 'donor_age' || /\b(age|year|yrs|old|साल|ఏళ్ళు)\b/i.test(cleanText))) {
        slots.age = Math.round(Number(ai.age));
      }
      if (ai.gender && ['male', 'female', 'other'].includes(ai.gender) && !slots.gender && (state === 'donor_gender' || /\b(male|female|man|woman|boy|girl|gender|पुरुष|महिला|పురుష|మహిళ)\b/i.test(cleanText))) {
        slots.gender = ai.gender;
      }
      if (Number(ai.weight_kg) >= 45 && Number(ai.weight_kg) <= 220 && !slots.weight_kg && (state === 'donor_weight' || /\b(kg|kilo|weight|वजन|బరువు)\b/i.test(cleanText))) {
        slots.weight_kg = Number(ai.weight_kg);
      }
      if (ai.blood_group && BLOOD_GROUPS.includes(ai.blood_group) && !slots.blood_group) slots.blood_group = ai.blood_group;
      if (typeof ai.platelets_ok === 'boolean' && state === 'donor_platelets') {
        slots.platelets_ok = ai.platelets_ok;
      }
    }
  }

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
          voicePrompt: copy.consentCancelled,
        };
      }
      return { text: 'Registration cancelled under DPDP Act 2023. Reply *Hi* anytime if you would like to join later!' };
    }
    if (!agreed) {
      if (isVoice) {
        return { voicePrompt: aiRes?.reply || copy.askConsent };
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
      const next = resolveNextVoiceDonorState(slots);
      await save(next);
      return {
        voicePrompt: defaultVoiceQuestionForState(next, slots, lang),
      };
    }
    await save('donor_name');
    return {
      text: `👤 *Step 3 of 7 — Full Name*\n━━━━━━━━━━━━━━━━━━━━\nPlease type your *Full Name* (as on your ID):`,
    };
  }

  // 3. Full Name
  if (state === 'donor_name') {
    const directClean = cleanSpokenName(cleanText);
    const aiName = aiRes?.ai?.full_name ? cleanSpokenName(aiRes.ai.full_name) : '';
    const name =
      directClean.length >= aiName.length && directClean.length >= 2 && directClean.length <= 45
        ? directClean
        : (slots.full_name || aiName || directClean);
    if (!name || name.length < 2) {
      return isVoice
        ? { voicePrompt: aiRes?.reply || copy.askName }
        : { text: 'Please enter your full name (at least 2 characters):' };
    }
    slots.full_name = name;
    if (isVoice) {
      const next = resolveNextVoiceDonorState(slots);
      await save(next);
      return { voicePrompt: defaultVoiceQuestionForState(next, slots, lang) };
    }
    await save('donor_age');
    return {
      text: `Nice to meet you, *${name}*! 🙏\n\nWhat is your *Age* in years? *(Must be between 18 and 65)*`,
    };
  }

  // 4. Age (18–65 Rule BR-01)
  if (state === 'donor_age') {
    const rawAge = aiRes?.ai?.age ?? parseNumber(cleanText);
    const age = slots.age || (rawAge ? Number(rawAge) : null);
    if (!age || age < 18 || age > 65) {
      if (rawAge && (Number(rawAge) < 18 || Number(rawAge) > 65)) {
        await save('ineligible_age');
        return isVoice
          ? { hangup: true, voicePrompt: copy.ageIneligible(slots.full_name || 'friend') }
          : { text: `🙏 ${copy.ageIneligible(slots.full_name || 'friend')}` };
      }
      return isVoice
        ? { voicePrompt: aiRes?.reply || copy.askAge(slots.full_name || 'friend') }
        : { text: 'Please reply with your valid age in years (18–65), e.g. *26*:' };
    }
    slots.age = Math.round(age);
    if (isVoice) {
      const next = resolveNextVoiceDonorState(slots);
      await save(next);
      return { voicePrompt: defaultVoiceQuestionForState(next, slots, lang) };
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
    const g = slots.gender || aiRes?.ai?.gender || parseGender(buttonId || cleanText);
    if (!g) {
      return isVoice
        ? { voicePrompt: aiRes?.reply || copy.askGender }
        : {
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
      const next = resolveNextVoiceDonorState(slots);
      await save(next);
      return { voicePrompt: defaultVoiceQuestionForState(next, slots, lang) };
    }
    await save('donor_weight');
    return {
      text: `⚖️ *Body Weight (in kg)*\n━━━━━━━━━━━━━━━━━━━━\nDonors must weigh at least *45 kg* (Rule BR-01).\nPlease type your weight in kg *(e.g. 65)*:`,
    };
  }

  // 6. Weight (>= 45 kg Rule BR-01)
  if (state === 'donor_weight') {
    const rawW = aiRes?.ai?.weight_kg ?? parseNumber(cleanText);
    const w = slots.weight_kg || (rawW ? Number(rawW) : null);
    if (!w || w < 20 || w > 250) {
      return isVoice
        ? { voicePrompt: aiRes?.reply || copy.askWeight }
        : { text: 'Please enter a valid body weight in kg (e.g. *65*):' };
    }
    if (w < 45) {
      await save('ineligible_weight');
      return isVoice
        ? { hangup: true, voicePrompt: copy.weightIneligible }
        : { text: `🙏 ${copy.weightIneligible}` };
    }
    slots.weight_kg = w;
    if (isVoice) {
      const next = resolveNextVoiceDonorState(slots);
      await save(next);
      return { voicePrompt: defaultVoiceQuestionForState(next, slots, lang) };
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
    const bg = slots.blood_group || aiRes?.ai?.blood_group || parseBloodGroup(rawBg, false);
    if (!bg) {
      return isVoice
        ? { voicePrompt: aiRes?.reply || copy.askBloodGroup }
        : {
            text: 'Please choose your exact Blood Group:',
            listTitle: 'Select Blood Group',
            listItems: BLOOD_GROUPS.map((g) => ({ id: `btn_donor_bg_${g}`, title: g })),
          };
    }
    slots.blood_group = bg;
    if (isVoice) {
      const next = resolveNextVoiceDonorState(slots);
      await save(next);
      return { voicePrompt: defaultVoiceQuestionForState(next, slots, lang) };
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
      return isVoice
        ? { voicePrompt: aiRes?.reply || copy.askPlatelets(slots.blood_group || '') }
        : {
            text: 'Please tap Yes or No for platelet donations:',
            buttons: [
              { id: 'btn_platelets_yes', title: '✅ Yes, Willing' },
              { id: 'btn_platelets_no', title: '❌ Whole Blood Only' },
            ],
          };
    }
    slots.platelets_ok = choice;
    slots.health_answers = slots.health_answers || {};
    await save('donor_health_1');
    return isVoice
      ? { voicePrompt: buildHealthBatchPrompt(1, true, lang) }
      : buildHealthBatchPrompt(1, false, lang);
  }

  // 9. Health Quick-Check Part 1 (Questions 1–5)
  if (state === 'donor_health_1') {
    const choice = parseHealthBatchChoice(cleanText, buttonId, 1, aiRes?.ai);
    if (!choice) {
      return isVoice
        ? { voicePrompt: aiRes?.reply || copy.askHealth1 }
        : buildHealthBatchPrompt(1, false, lang);
    }

    const isClear = choice === 'clear';
    slots.health_answers = slots.health_answers || {};
    slots.health_answers.batch1_clear = isClear;
    if (!isClear) slots.health_clear = false;
    await save('donor_health_2');

    if (!isClear && isVoice) {
      return { voicePrompt: `${copy.healthPauseNote} ${copy.askHealth2}` };
    }
    return isVoice
      ? { voicePrompt: buildHealthBatchPrompt(2, true, lang) }
      : buildHealthBatchPrompt(2, false, lang);
  }

  // 10. Health Quick-Check Part 2 (Questions 6–10)
  if (state === 'donor_health_2') {
    const choice = parseHealthBatchChoice(cleanText, buttonId, 2, aiRes?.ai);
    if (!choice) {
      return isVoice
        ? { voicePrompt: aiRes?.reply || copy.askHealth2 }
        : buildHealthBatchPrompt(2, false, lang);
    }

    const isClear = choice === 'clear';
    slots.health_answers = slots.health_answers || {};
    slots.health_answers.batch2_clear = isClear;
    slots.health_clear = Boolean(slots.health_answers.batch1_clear && isClear);
    await save('donor_city');
    if (isVoice) {
      return { voicePrompt: copy.askLocation };
    }
    return {
      text:
        `📍 *Step 7 of 7 — City & Area*\n━━━━━━━━━━━━━━━━━━━━\n` +
        `Please send your *📍 WhatsApp Location Pin* (📎 → Location) OR type your *City, Area, or 6-digit Pincode* *(e.g. Madhapur Hyderabad or 500081)*:`,
    };
  }

  // 11. City & Area (or WhatsApp GPS Pin)
  if (state === 'donor_city') {
    const locQuery = aiRes?.ai?.location_text || cleanText;
    const loc = await resolveLocation(locationObj, locQuery);
    if (!loc.resolved || !loc.lat) {
      return isVoice
        ? { voicePrompt: aiRes?.reply || copy.locationUnclear }
        : {
            text: 'Could not locate that exact address. Please share your *📍 WhatsApp Location Pin* (📎 → Location) or enter your *City + Area / Pincode*:',
          };
    }
    slots.location = loc;
    slots.city = loc.city || loc.name;
    slots.area = loc.area || locQuery || loc.city;
    await save('donor_radius');

    if (isVoice) {
      return {
        voicePrompt: copy.askRadius(slots.area, slots.city),
      };
    }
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
        ? { voicePrompt: aiRes?.reply || copy.askRadius(slots.area || '', slots.city || 'India') }
        : {
            text: 'Please choose your travel limit:',
            listTitle: 'Choose Travel Radius',
            listItems: TRAVEL_OPTIONS.map((r) => ({ id: `btn_radius_${r}`, title: `${r} KM` })),
          };
    }

    slots.travel_radius_km = TRAVEL_OPTIONS.reduce((prev, curr) =>
      Math.abs(curr - km) < Math.abs(prev - km) ? curr : prev
    );

    const saved = await persistDonorProfile(slots);
    await save('donor_completed', { ...slots, donor_id: saved.donorId });

    const statusLine = saved.health_clear
      ? '🟢 *Status: ACTIVE* — Ready for live emergency alerts!'
      : '⏸️ *Status: PAUSED (Clinical Cooling Period)* — You can reactivate once fit.';

    const waSuccessCard =
      `🎉 *DONOR REGISTRATION COMPLETE!* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
      `Welcome to BloodNorms, *${saved.full_name}*!\n\n` +
      `• 🩸 *Blood Group:* *${saved.blood_group}*${saved.platelets_ok ? ' (+ Platelets)' : ''}\n` +
      `• 📍 *Area:* ${saved.area}, ${saved.city}\n` +
      `• 🚗 *Travel Radius:* ${saved.travel_radius_km} KM\n` +
      `• ${statusLine}\n\n` +
      `You will receive emergency alerts via both *WhatsApp & Phone Call* whenever a nearby patient needs you.\n\n` +
      `📱 *Manage Donor Profile:* https://bloodnorms.vercel.app/#/donor`;

    if (isVoice) {
      sendWhatsAppMessage(toWhatsAppDigits(phone), { text: waSuccessCard }).catch(() => {});
      const spokenStatus = saved.health_clear
        ? 'Your profile is now active for emergency alerts.'
        : 'Your profile is saved with a temporary health pause until cleared.';
      const englishFinale =
        `Congratulations ${saved.full_name}! You are now registered as a BloodNorms ${saved.blood_group} donor in ${saved.area}, ${saved.city} within ${saved.travel_radius_km} kilometers. ${spokenStatus} We have sent your digital donor card to your WhatsApp right now. Thank you for saving lives!`;
      const finalSpeech = await localizeVoiceAnnouncement(englishFinale, lang);
      return {
        hangup: true,
        voicePrompt: finalSpeech,
      };
    }

    return { text: waSuccessCard };
  }

  return isVoice
    ? { hangup: true, voicePrompt: copy.noInputBye }
    : { text: 'Your donor profile is already active! Reply *Hi* anytime to start a new menu.' };
}

module.exports = {
  HEALTH_QUESTIONS,
  startDonorRegistration,
  handleDonorRegistrationTurn,
  persistDonorProfile,
};
