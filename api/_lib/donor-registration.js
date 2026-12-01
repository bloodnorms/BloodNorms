// ============================================================================
// BloodNorms | api/_lib/donor-registration.js
// Unified Multi-Channel Donor Onboarding State Machine (WhatsApp & Phone Call)
// Mirrors all 8 stages & 10 NBTC clinical questions from the Flutter app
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

const CONSENT_SUMMARY_VOICE =
  'Before registering, please confirm our 6-point Donor Charter: Blood donation is 100 percent free and voluntary, your number is kept private until you accept an emergency alert, you confirm age 18 to 65 and weight at least 45 kg, and you agree to emergency calls and WhatsApp alerts under DPDP privacy rules. Press 1 or say Agree to continue, or Press 2 to cancel.';

/**
 * Starts donor registration on either WhatsApp or Voice.
 */
async function startDonorRegistration({ sessionKey, channel, phone, lang = 'en' }) {
  const phoneE164 = toE164(phone);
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

  // Phone call starts with quick WhatsApp verification on the caller's number
  await saveSession({
    sessionKey,
    channel: 'voice_keypad',
    phone: phoneE164,
    state: 'donor_consents',
    slots: { ...baseSlots, whatsapp_same_number: true },
    language: lang,
  });
  return {
    voicePrompt: `Thank you for choosing to become a blood donor! Your calling number is automatically captured for both calls and WhatsApp passes. ${CONSENT_SUMMARY_VOICE}`,
    numDigits: 1,
    nextState: 'donor_consents',
  };
}

function buildHealthBatchPrompt(batchIndex, isVoice) {
  const start = batchIndex === 1 ? 0 : 5;
  const slice = HEALTH_QUESTIONS.slice(start, start + 5);
  if (isVoice) {
    const listed = slice.map((q, i) => `${start + i + 1}: ${q}`).join('. ');
    return `Clinical Health Check Part ${batchIndex} of 2. Do ANY of these apply to you? ${listed}. Press 1 or say No if NONE of these apply. Press 2 or say Yes if any apply.`;
  }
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

  // Upsert by matching trailing 10 digits if already registered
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

function parseHealthBatchChoice(cleanText, buttonId, batchNo) {
  if (buttonId === `btn_health_${batchNo}_clear`) return 'clear';
  if (buttonId === `btn_health_${batchNo}_yes`) return 'issue';
  const s = String(cleanText || '').trim().toLowerCase();
  if (s === '1' || /\b(no|none|nothing|never|healthy|all clear|no issues|not applying|kadu|nahi)\b/i.test(s)) {
    return 'clear';
  }
  if (s === '2' || /\b(yes|yeah|yup|some|apply|fever|cold|surgery|tattoo|alcohol|pregnant|medicine|vaccine|haan)\b/i.test(s)) {
    return 'issue';
  }
  return null;
}

/**
 * Processes one turn of the Donor Onboarding flow on WhatsApp OR Phone Call.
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

  const save = (nextState, nextSlots = slots) =>
    saveSession({
      sessionKey,
      channel: isVoice ? 'voice_keypad' : 'whatsapp',
      phone,
      state: nextState,
      slots: nextSlots,
      language: lang,
    });

  // 1. Optional Email (WhatsApp step before consents)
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
    if (isVoice) {
      return { voicePrompt: CONSENT_SUMMARY_VOICE, numDigits: 1 };
    }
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
      buttonId === 'btn_consent_agree' || parseYesNo(cleanText) === true;
    const declined =
      buttonId === 'btn_consent_cancel' || parseYesNo(cleanText) === false;

    if (declined) {
      await save('cancelled', slots);
      if (isVoice) {
        return {
          hangup: true,
          voicePrompt: 'Registration cancelled. You can call or message Hi anytime if you change your mind. Take care!',
        };
      }
      return { text: 'Registration cancelled under DPDP Act 2023. Reply *Hi* anytime if you would like to join later!' };
    }
    if (!agreed) {
      return isVoice
        ? { voicePrompt: `I did not catch that. ${CONSENT_SUMMARY_VOICE}`, numDigits: 1 }
        : {
            text: 'Please tap *Agree All* to continue registering as a BloodNorms volunteer donor:',
            buttons: [
              { id: 'btn_consent_agree', title: '✅ Agree All (6/6)' },
              { id: 'btn_consent_cancel', title: '❌ Cancel' },
            ],
          };
    }

    await save('donor_name');
    if (isVoice) {
      return {
        voicePrompt: 'Step 1: Please say your full legal name clearly after the beep.',
        input: 'speech',
        speechTimeout: '2',
      };
    }
    return {
      text: `👤 *Step 3 of 7 — Full Name*\n━━━━━━━━━━━━━━━━━━━━\nPlease type your *Full Name* (as on your ID):`,
    };
  }

  // 3. Full Name
  if (state === 'donor_name') {
    const name = cleanSpokenName(cleanText);
    if (!name || name.length < 2) {
      return isVoice
        ? { voicePrompt: 'Sorry, I did not catch your name. Please say your full name clearly.', input: 'speech' }
        : { text: 'Please enter your full name (at least 2 characters):' };
    }
    slots.full_name = name;
    await save('donor_age');
    if (isVoice) {
      return {
        voicePrompt: `Thank you, ${name}. What is your age in years? Donors must be between 18 and 65.`,
        numDigits: 2,
      };
    }
    return {
      text: `Nice to meet you, *${name}*! 🙏\n\nWhat is your *Age* in years? *(Must be between 18 and 65)*`,
    };
  }

  // 4. Age (18–65 Rule BR-01)
  if (state === 'donor_age') {
    const age = parseNumber(cleanText);
    if (!age || age < 18 || age > 65) {
      if (age && (age < 18 || age > 65)) {
        await save('ineligible_age');
        const msg = `Clinical eligibility under NBTC guidelines requires blood donors to be between 18 and 65 years old. Thank you for stepping forward, ${slots.full_name}!`;
        return isVoice ? { hangup: true, voicePrompt: msg } : { text: `🙏 ${msg}` };
      }
      return isVoice
        ? { voicePrompt: 'Please enter or say your age in years, between 18 and 65.', numDigits: 2 }
        : { text: 'Please reply with your valid age in years (18–65), e.g. *26*:' };
    }
    slots.age = Math.round(age);
    await save('donor_gender');
    if (isVoice) {
      return {
        voicePrompt: 'What is your gender? Press 1 or say Male, Press 2 or say Female, Press 3 or say Other.',
        numDigits: 1,
      };
    }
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
    const g = parseGender(buttonId || cleanText);
    if (!g) {
      return isVoice
        ? { voicePrompt: 'Press 1 for Male, 2 for Female, or 3 for Other.', numDigits: 1 }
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
    await save('donor_weight');
    if (isVoice) {
      return {
        voicePrompt: 'What is your weight in kilograms? Minimum 45 kg is required for safe donation.',
        numDigits: 3,
      };
    }
    return {
      text: `⚖️ *Body Weight (in kg)*\n━━━━━━━━━━━━━━━━━━━━\nDonors must weigh at least *45 kg* (Rule BR-01).\nPlease type your weight in kg *(e.g. 65)*:`,
    };
  }

  // 6. Weight (>= 45 kg Rule BR-01)
  if (state === 'donor_weight') {
    const w = parseNumber(cleanText);
    if (!w || w < 20 || w > 250) {
      return isVoice
        ? { voicePrompt: 'Please say or enter your weight in kilograms, for example 65.', numDigits: 3 }
        : { text: 'Please enter a valid body weight in kg (e.g. *65*):' };
    }
    if (w < 45) {
      await save('ineligible_weight');
      const msg = 'Per clinical safety guidelines (Rule BR-01), blood donors must weigh at least 45 kg. Please register once eligible. Thank you!';
      return isVoice ? { hangup: true, voicePrompt: msg } : { text: `🙏 ${msg}` };
    }
    slots.weight_kg = w;
    await save('donor_blood_group');
    if (isVoice) {
      return {
        voicePrompt:
          'Step 4: What is your blood group? Say your blood group clearly like O positive or B negative, OR press 1 for O positive, 2 for O negative, 3 for A positive, 4 for A negative, 5 for B positive, 6 for B negative, 7 for AB positive, or 8 for AB negative.',
        numDigits: 1,
        hints: 'O positive, O negative, A positive, A negative, B positive, B negative, AB positive, AB negative',
      };
    }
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
    const bg = parseBloodGroup(rawBg, isVoice);
    if (!bg) {
      return isVoice
        ? {
            voicePrompt: 'I did not catch your blood group. Press 1 for O positive, 2 for O negative, 3 for A positive, 4 for A negative, 5 for B positive, 6 for B negative, 7 for AB positive, 8 for AB negative.',
            numDigits: 1,
          }
        : {
            text: 'Please choose your exact Blood Group:',
            listTitle: 'Select Blood Group',
            listItems: BLOOD_GROUPS.map((g) => ({ id: `btn_donor_bg_${g}`, title: g })),
          };
    }
    slots.blood_group = bg;
    await save('donor_platelets');
    if (isVoice) {
      return {
        voicePrompt: `${bg} recorded. Are you also willing to donate platelets if needed for critical cancer or dengue patients? Press 1 or say Yes, or Press 2 or say No.`,
        numDigits: 1,
      };
    }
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
    const choice =
      buttonId === 'btn_platelets_yes'
        ? true
        : buttonId === 'btn_platelets_no'
        ? false
        : parseYesNo(cleanText);
    if (choice === null) {
      return isVoice
        ? { voicePrompt: 'Press 1 or say Yes for platelets, or Press 2 for Whole Blood only.', numDigits: 1 }
        : {
            text: 'Please tap Yes or No for platelet donations:',
            buttons: [
              { id: 'btn_platelets_yes', title: '✅ Yes, Willing' },
              { id: 'btn_platelets_no', title: '❌ Whole Blood Only' },
            ],
          };
    }
    slots.platelets_ok = choice;
    slots.health_answers = {};
    await save('donor_health_1');
    return isVoice
      ? { voicePrompt: buildHealthBatchPrompt(1, true), numDigits: 1 }
      : buildHealthBatchPrompt(1, false);
  }

  // 9. Health Quick-Check Part 1 (Questions 1–5)
  if (state === 'donor_health_1') {
    const choice = parseHealthBatchChoice(cleanText, buttonId, 1);

    if (!choice) {
      return isVoice
        ? { voicePrompt: 'Did any of the 5 health conditions apply? Press 1 or say No if none apply, or Press 2 if any apply.', numDigits: 1 }
        : buildHealthBatchPrompt(1, false);
    }

    const isClear = choice === 'clear';
    slots.health_answers.batch1_clear = isClear;
    if (!isClear) slots.health_clear = false;
    await save('donor_health_2');

    if (!isClear && isVoice) {
      return {
        voicePrompt: `Noted — we will mark a temporary clinical pause for safety. ${buildHealthBatchPrompt(2, true)}`,
        numDigits: 1,
      };
    }
    return isVoice
      ? { voicePrompt: buildHealthBatchPrompt(2, true), numDigits: 1 }
      : buildHealthBatchPrompt(2, false);
  }

  // 10. Health Quick-Check Part 2 (Questions 6–10)
  if (state === 'donor_health_2') {
    const choice = parseHealthBatchChoice(cleanText, buttonId, 2);

    if (!choice) {
      return isVoice
        ? { voicePrompt: 'Press 1 or say No if none of the remaining conditions apply, or Press 2 if any apply.', numDigits: 1 }
        : buildHealthBatchPrompt(2, false);
    }

    const isClear = choice === 'clear';
    slots.health_answers.batch2_clear = isClear;
    slots.health_clear = Boolean(slots.health_answers.batch1_clear && isClear);
    await save('donor_city');
    if (isVoice) {
      return {
        voicePrompt:
          'Step 7: Almost done! Please say your City and Area, or press a 6-digit pincode. For example, Banjara Hills Hyderabad, or 500034.',
        input: 'speech dtmf',
      };
    }
    return {
      text:
        `📍 *Step 7 of 7 — City & Area*\n━━━━━━━━━━━━━━━━━━━━\n` +
        `Please send your *📍 WhatsApp Location Pin* (📎 → Location) OR type your *City, Area, or 6-digit Pincode* *(e.g. Madhapur Hyderabad or 500081)*:`,
    };
  }

  // 11. City & Area (or WhatsApp GPS Pin)
  if (state === 'donor_city') {
    const loc = await resolveLocation(locationObj, cleanText);
    if (!loc.resolved || !loc.lat) {
      return isVoice
        ? {
            voicePrompt: 'Sorry, I could not find that exact location. Please clearly say your City and Area, or enter a 6-digit pincode.',
            input: 'speech dtmf',
          }
        : {
            text: 'Could not locate that exact address. Please share your *📍 WhatsApp Location Pin* (📎 → Location) or enter your *City + Area / Pincode*:',
          };
    }
    slots.location = loc;
    slots.city = loc.city || loc.name;
    slots.area = loc.area || cleanText || loc.city;
    await save('donor_radius');

    if (isVoice) {
      return {
        voicePrompt:
          `Location saved as ${slots.area}, ${slots.city}. Finally, how far can you travel for emergency blood requests? Press 1 for 5 kilometers, Press 2 for 10 kilometers, Press 3 for 25 kilometers, or Press 4 for 50 kilometers.`,
        numDigits: 1,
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
    } else if (isVoice) {
      const voiceRadiusMap = { '1': 5, '2': 10, '3': 25, '4': 50, '5': 100, '3 km': 3 };
      km = voiceRadiusMap[cleanText] || parseNumber(cleanText);
    } else {
      km = parseNumber(cleanText);
    }

    if (!km || km < 1 || km > 200) {
      return isVoice
        ? { voicePrompt: 'Press 1 for 5 km, 2 for 10 km, 3 for 25 km, or 4 for 50 km.', numDigits: 1 }
        : {
            text: 'Please choose your travel limit:',
            listTitle: 'Choose Travel Radius',
            listItems: TRAVEL_OPTIONS.map((r) => ({ id: `btn_radius_${r}`, title: `${r} KM` })),
          };
    }

    // Snap to closest supported step in TRAVEL_OPTIONS if non-exact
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
      // Sync confirmation immediately to WhatsApp so caller also gets their digital pass!
      sendWhatsAppMessage(toWhatsAppDigits(phone), { text: waSuccessCard }).catch(() => {});
      const spokenStatus = saved.health_clear
        ? 'Your profile is now active for emergency alerts.'
        : 'Your profile is saved with a temporary health pause until cleared.';
      return {
        hangup: true,
        voicePrompt: `Congratulations ${saved.full_name}! You are now registered as a BloodNorms ${saved.blood_group} donor in ${saved.area}, ${saved.city} within ${saved.travel_radius_km} kilometers. ${spokenStatus} We have sent your confirmation card on WhatsApp. Thank you for saving lives!`,
      };
    }

    return { text: waSuccessCard };
  }

  return isVoice
    ? { hangup: true, voicePrompt: 'Thank you for registering with BloodNorms. Goodbye!' }
    : { text: 'Your donor profile is already active! Reply *Hi* anytime to start a new menu.' };
}

module.exports = {
  HEALTH_QUESTIONS,
  startDonorRegistration,
  handleDonorRegistrationTurn,
  persistDonorProfile,
};
