// ============================================================================
// BloodNorms | api/_lib/cold-outreach.js
// Isolated Cold-Outreach Verification & Onboarding Flow:
//   - Uploaded CSV contacts (even existing numbers) start cleanly as `state: 'pending'`
//   - Supports `Mobile Number, Full Name, Date of Birth (DD-MM-YYYY), Gender, Blood Group`
//   - Displays `Age: <N> yrs (<DD-MM-YYYY>)` and enforces asking ANY missing fields (Blood Group, DOB, Gender)
//   - Option 1 [📍 Share Location] ALWAYS asks Blood Group right after location resolves
//   - Completion prompts [🩸 Need Blood] & [✏️ Edit All Details] (/#/donor/edit)
// ============================================================================

'use strict';

const { sbFetch, getSession, saveSession } = require('./supabase');
const { last10, toE164, toWhatsAppDigits } = require('./phone');
const { resolveLocation } = require('./geo');
const { parseBloodGroup, parseNumber, parseGender, cleanSpokenName } = require('./ai-parser');
const {
  BLOOD_GROUPS,
  DONOR_SELECT_COLUMNS,
  findDonorByPhone,
} = require('./donor-registration');
const { recordFiveDayCheckinStamp } = require('./checkin-scheduler');

const COLD_BUTTON_IDS = {
  SHARE_LOC: 'btn_cold_share_loc',
  BLOOD_GROUP: 'btn_cold_blood_group',
  NOT_MINE: 'btn_cold_not_mine',
  EDIT_PORTAL: 'btn_open_edit_portal',
};

const COLD_END_BUTTONS = [
  { id: 'btn_role_need_blood', title: '🩸 Need Blood' },
  { id: COLD_BUTTON_IDS.EDIT_PORTAL, title: '✏️ Edit All Details' },
];

/**
 * Parses DD-MM-YYYY, DD/MM/YYYY, DD.MM.YYYY, YYYY-MM-DD, or Excel serial numbers
 * into a strictly validated `{ iso: 'YYYY-MM-DD', display: 'DD-MM-YYYY' }` object.
 */
function parseDobFlexible(raw) {
  if (raw === null || raw === undefined) return null;
  const s = String(raw).trim();
  if (!s) return null;

  let year = 0;
  let month = 0;
  let day = 0;

  let m = s.match(/^(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})$/);
  if (m) {
    day = parseInt(m[1], 10);
    month = parseInt(m[2], 10);
    year = parseInt(m[3], 10);
  } else {
    m = s.match(/^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})/);
    if (m) {
      year = parseInt(m[1], 10);
      month = parseInt(m[2], 10);
      day = parseInt(m[3], 10);
    } else if (/^\d{5}$/.test(s)) {
      // Excel serial date (days since 1899-12-30)
      const ms = Date.UTC(1899, 11, 30) + parseInt(s, 10) * 86400000;
      const d = new Date(ms);
      year = d.getUTCFullYear();
      month = d.getUTCMonth() + 1;
      day = d.getUTCDate();
    } else {
      return null;
    }
  }

  const currentYear = new Date().getFullYear();
  if (year < 1930 || year > currentYear || month < 1 || month > 12 || day < 1 || day > 31) {
    return null;
  }

  const probe = new Date(Date.UTC(year, month - 1, day));
  if (
    probe.getUTCFullYear() !== year ||
    probe.getUTCMonth() !== month - 1 ||
    probe.getUTCDate() !== day
  ) {
    return null;
  }

  const dd = String(day).padStart(2, '0');
  const mm = String(month).padStart(2, '0');
  return {
    iso: `${year}-${mm}-${dd}`,
    display: `${dd}-${mm}-${year}`,
  };
}

function formatDobDisplay(isoOrRaw) {
  const parsed = parseDobFlexible(isoOrRaw);
  return parsed ? parsed.display : '';
}

function computeAgeFromDob(dob) {
  const parsed = parseDobFlexible(dob);
  const iso = parsed ? parsed.iso : null;
  if (!iso) return null;
  const [y, m, d] = iso.split('-').map((n) => parseInt(n, 10));
  const now = new Date();
  let age = now.getFullYear() - y;
  const curMonth = now.getMonth() + 1;
  const curDay = now.getDate();
  if (curMonth < m || (curMonth === m && curDay < d)) age -= 1;
  return age >= 1 && age <= 120 ? age : null;
}

function dobFromAge(ageNum) {
  const validAge = Math.min(100, Math.max(10, Math.round(Number(ageNum) || 25)));
  const yr = new Date().getFullYear() - validAge;
  return `${yr}-01-15`;
}

function formatGenderLabel(g) {
  const low = String(g || '').trim().toLowerCase();
  if (low === 'male' || low === 'm') return 'Male';
  if (low === 'female' || low === 'f') return 'Female';
  if (low === 'other' || low === 'o') return 'Other';
  return '';
}

function formatAgeAndDobLine(profile = {}) {
  const parsed = parseDobFlexible(profile.dobIso || profile.dob || '');
  if (parsed) {
    const computedAge = computeAgeFromDob(parsed.iso);
    if (computedAge !== null) {
      return `${computedAge} yrs (${parsed.display})`;
    }
    return parsed.display;
  }
  if (profile.age && Number(profile.age) > 0) {
    return `${Math.round(Number(profile.age))} yrs`;
  }
  return 'Not provided';
}

/**
 * Exact approved message body explaining BloodNorms' agent workflow,
 * showing pre-loaded details (`Age: N yrs (DD-MM-YYYY)`, `Gender`, `Blood Group`) for confirmation,
 * placing visual-check notice right before the Arkiolabs / Founder signature at the very end.
 * Stays safely <= 1024 characters for Meta WhatsApp Interactive & Template limits.
 */
function buildColdOutreachText(profile = {}) {
  const cleanName = String(profile.name || 'Not provided').trim().slice(0, 60) || 'Not provided';
  const cleanBg = BLOOD_GROUPS.includes(String(profile.bloodGroup || '').toUpperCase())
    ? String(profile.bloodGroup).toUpperCase()
    : 'Not confirmed';
  const cleanPhone = String(profile.phone || 'This number').trim().slice(0, 24);
  const ageDobText = formatAgeAndDobLine(profile);
  const cleanGender = formatGenderLabel(profile.gender) || 'Not provided';

  const body =
    `Hello, we are *BloodNorms*, an emergency blood finder agent.\n\n` +
    `Instead of posting urgent stories, statuses, or asking friends everywhere, just message *Hi* here → tap *Need Blood* → share Group, Hospital & Patient Details: we show nearest blood banks AND our AI agent calls & WhatsApps nearby donors, confirms who can donate, and shares verified matches with you!\n\n` +
    `Please confirm these details we have on file:\n` +
    `• *Name:* ${cleanName}\n` +
    `• *Phone Number:* ${cleanPhone}\n` +
    `• *Age:* ${ageDobText}\n` +
    `• *Gender:* ${cleanGender}\n` +
    `• *Blood Group:* *${cleanBg}*\n\n` +
    `If your details match, please share your location below so nearby patients needing blood can reach you!\n\n` +
    `Please check the visual guide above carefully before testing or tapping anything.\n\n` +
    `_BloodNorms — an open-source emergency blood network powered by *Arkiolabs* (Founder: Sivamanikanta Mallipurapu (GGU 3rd yr CSE) — https://linkedin.com/in/sivamanikanta-mallipurapu , let's connect!)._`;

  return body.length <= 1020 ? body : `${body.slice(0, 1017)}...`;
}

function buildColdOutreachInteractivePayload(profile = {}) {
  return {
    text: buildColdOutreachText(profile),
    buttons: [
      { id: COLD_BUTTON_IDS.SHARE_LOC, title: '📍 Share Location' },
      { id: COLD_BUTTON_IDS.BLOOD_GROUP, title: '🩸 Blood Group' },
      { id: COLD_BUTTON_IDS.NOT_MINE, title: '✏️ Details Not Mine' },
    ],
    eventType: 'cold_outreach_interactive',
  };
}

function buildColdBloodGroupList(prefixText) {
  return {
    text: prefixText,
    listTitle: 'Choose Blood Group',
    sectionTitle: 'Blood Groups',
    listItems: BLOOD_GROUPS.map((g) => ({
      id: `btn_cold_bg_${g}`,
      title: g,
      description: `Confirm ${g} blood group`,
    })),
  };
}

function buildEditPortalInstructionsPayload() {
  return {
    text:
      `✏️ *Edit Any Donor Detail Anytime* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
      `To update your *Name, Blood Group, Gender, Age, Weight, Email, Location, Radius, or Alert Status*, open our number-verified portal:\n\n` +
      `👉 https://bloodnorms.vercel.app/#/donor/edit\n\n` +
      `1. Enter your mobile number & tap *Send WhatsApp OTP*\n` +
      `2. Enter the 6-digit code sent here on WhatsApp\n` +
      `3. Save — your updated donor card appears back here right away!`,
  };
}

function buildColdGenderButtonsPayload(promptText) {
  return {
    text: promptText,
    buttons: [
      { id: 'btn_cold_gender_male', title: 'Male' },
      { id: 'btn_cold_gender_female', title: 'Female' },
      { id: 'btn_cold_gender_other', title: 'Other' },
    ],
  };
}

async function saveColdProfileSnapshot(phoneE164, profile = {}) {
  const tail10 = last10(phoneE164);
  if (!tail10 || tail10.length < 10) return null;
  return saveSession({
    sessionKey: `cold_campaign:${tail10}`,
    channel: 'whatsapp',
    phone: toE164(tail10),
    state: 'cold_invited',
    slots: { coldProfile: profile, invitedAt: Date.now() },
    ttlMinutes: 60 * 24 * 60,
  }).catch(() => null);
}

async function loadColdProfileSnapshot(phoneE164, slots = {}) {
  if (slots?.coldProfile && Object.keys(slots.coldProfile).length > 0) {
    return slots.coldProfile;
  }
  const tail10 = last10(phoneE164);
  if (tail10) {
    const snap = await getSession(`cold_campaign:${tail10}`);
    if (snap?.slots?.coldProfile) return snap.slots.coldProfile;
  }
  const donor = await findDonorByPhone(phoneE164);
  if (!donor) {
    return { phone: phoneE164, dobMissing: true, genderMissing: true, bloodGroupMissing: true };
  }
  const parsedDob = parseDobFlexible(donor.dob);
  const bgValid = BLOOD_GROUPS.includes(String(donor.blood_group || '').toUpperCase());
  const genderNorm = formatGenderLabel(donor.gender).toLowerCase();
  return {
    donorId: donor.id,
    name: donor.full_name || donor.first_name || 'Friend',
    bloodGroup: bgValid ? String(donor.blood_group).toUpperCase() : '',
    phone: donor.phone || phoneE164,
    dobIso: parsedDob ? parsedDob.iso : null,
    dobDisplay: parsedDob ? parsedDob.display : null,
    age: parsedDob ? computeAgeFromDob(parsedDob.iso) : null,
    gender: genderNorm || 'male',
    dobMissing: !parsedDob,
    genderMissing: !genderNorm,
    bloodGroupMissing: !bgValid,
  };
}

/**
 * Checks if any required donor field is still missing after Blood Group + Location
 * (e.g. Date of Birth or Gender wasn't present in the uploaded CSV).
 * Returns either the next question payload or null if ready to finalize!
 */
async function promptNextMissingFieldIfAny({ sessionKey, phoneE164, slots, coldProfile }) {
  if (coldProfile.dobMissing || (!coldProfile.dobIso && !coldProfile.age)) {
    await saveSession({
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'cold_awaiting_dob',
      slots: { ...slots, coldProfile },
    });
    return {
      text:
        `🎂 *One More Detail — Date of Birth*\n━━━━━━━━━━━━━━━━━━━━\n` +
        `Your Date of Birth wasn't included in our list.\n\n` +
        `Please reply with your *Date of Birth* in *DD-MM-YYYY* format *(e.g. 12-06-2004)* — or your *Age* in years *(18–65)*:`,
    };
  }

  if (coldProfile.genderMissing || !['male', 'female', 'other'].includes(String(coldProfile.gender || '').toLowerCase())) {
    await saveSession({
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'cold_awaiting_gender',
      slots: { ...slots, coldProfile },
    });
    return buildColdGenderButtonsPayload(
      `🧑 *Quick Confirmation — Gender*\n━━━━━━━━━━━━━━━━━━━━\nPlease select your *Gender* so health screening stays tailored:`
    );
  }

  return null;
}

/**
 * Promotes/upserts verified donor details (`state: 'active'` when aged 18–65, `is_away: false`)
 * cleanly into `public.donors` + `public.donor_location` ONLY after user confirmation.
 */
async function finalizeColdVerifiedDonor({ phoneE164, sessionKey, coldProfile, location }) {
  const existingDonor = await findDonorByPhone(phoneE164);
  const fullName = String(coldProfile.name || existingDonor?.full_name || 'BloodNorms Donor')
    .replace(/\s+/g, ' ')
    .trim();
  const firstName = fullName.split(/\s+/)[0] || fullName;
  const bloodGroup = BLOOD_GROUPS.includes(coldProfile.bloodGroup)
    ? coldProfile.bloodGroup
    : (existingDonor?.blood_group || 'O+');
  const gender = ['male', 'female', 'other'].includes(String(coldProfile.gender || '').toLowerCase())
    ? String(coldProfile.gender).toLowerCase()
    : (existingDonor?.gender || 'male');

  const parsedDob = parseDobFlexible(coldProfile.dobIso || coldProfile.dob || '');
  const dob = parsedDob
    ? parsedDob.iso
    : (coldProfile.age ? dobFromAge(coldProfile.age) : (existingDonor?.dob || dobFromAge(25)));
  const computedAge = computeAgeFromDob(dob) ?? Number(coldProfile.age) ?? 25;
  const ageEligible = computedAge >= 18 && computedAge <= 65;

  const area = location?.area || location?.city || location?.name || existingDonor?.area || '';
  const city = location?.city || location?.name || existingDonor?.city || 'India';
  const travelKm = Number(existingDonor?.travel_radius_km || existingDonor?.max_travel_km) || 10;
  const nowIso = new Date().toISOString();

  const donorPayload = {
    full_name: fullName,
    first_name: firstName,
    phone: existingDonor?.phone || phoneE164,
    whatsapp_number: toWhatsAppDigits(phoneE164),
    blood_group: bloodGroup,
    dob,
    gender,
    weight_kg: Number(existingDonor?.weight_kg) || 60,
    platelets_ok: existingDonor?.platelets_ok ?? true,
    health_clear: ageEligible,
    consents_accepted: true,
    city,
    area,
    travel_radius_km: travelKm,
    max_travel_km: travelKm,
    state: ageEligible ? 'active' : 'paused',
    is_away: !ageEligible,
    away_reason: ageEligible ? null : `age_ineligible_${computedAge}`,
    registered_via: 'whatsapp_cold_verified',
    updated_at: nowIso,
  };

  let donorId = existingDonor?.id || null;
  if (donorId) {
    const patchRes = await sbFetch(`/rest/v1/donors?id=eq.${encodeURIComponent(donorId)}&select=${DONOR_SELECT_COLUMNS}`, {
      method: 'PATCH',
      headers: { Prefer: 'return=representation' },
      body: donorPayload,
    });
    if (!patchRes.ok) {
      console.error('[cold-outreach] donor PATCH failed:', patchRes.status, patchRes.data);
    }
  } else {
    const insRes = await sbFetch('/rest/v1/donors', {
      method: 'POST',
      headers: { Prefer: 'return=representation' },
      body: { ...donorPayload, created_at: nowIso },
    });
    if (insRes.ok && Array.isArray(insRes.data) && insRes.data[0]?.id) {
      donorId = insRes.data[0].id;
    } else {
      console.error('[cold-outreach] donor POST failed:', insRes.status, insRes.data);
    }
  }

  if (donorId && Number.isFinite(Number(location?.lat)) && Number.isFinite(Number(location?.lng))) {
    await sbFetch('/rest/v1/donor_location?on_conflict=donor_id', {
      method: 'POST',
      headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
      body: {
        donor_id: donorId,
        home_lat: Number(location.lat),
        home_lng: Number(location.lng),
        area: area || city,
        city,
        max_travel_km: travelKm,
      },
    }).catch(() => {});
  }

  await Promise.all([
    saveSession({
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'awaiting_role',
      slots: {},
    }),
    recordFiveDayCheckinStamp(phoneE164, 'cold_outreach_verified'),
  ]);

  const savedPlace = [area, city && city !== area ? city : ''].filter(Boolean).join(', ') || 'Verified Location';
  const dobDisp = formatDobDisplay(dob);
  const ageStr = dobDisp ? `${computedAge} yrs (${dobDisp})` : `${computedAge} yrs`;
  const statusDisplay = ageEligible
    ? '🟢 *Status:* Active (Nearby patients can reach you in real emergencies)'
    : `⏸️ *Status:* Saved (Volunteer donor alerts activate automatically once aged 18–65; you can use *Need Blood* anytime!)`;

  return {
    text:
      `✅ *THANK YOU, ${firstName.toUpperCase()} — DETAILS CONFIRMED & SAVED!* 🩸🎉\n` +
      `━━━━━━━━━━━━━━━━━━━━\n` +
      `• 👤 *Name:* ${fullName}\n` +
      `• 🩸 *Blood Group:* *${bloodGroup}*\n` +
      `• 🎂 *Age:* ${ageStr}\n` +
      `• 🧑 *Gender:* ${formatGenderLabel(gender) || gender}\n` +
      `• 📍 *Location:* *${savedPlace}*\n` +
      `• ${statusDisplay}\n\n` +
      `Need blood for someone right now or want to update any detail? Tap below:`,
    buttons: COLD_END_BUTTONS,
  };
}

function isColdOutreachEvent({ state = '', buttonId = '', text = '', messageObj = {} }) {
  if (String(state).startsWith('cold_')) return true;
  if (Object.values(COLD_BUTTON_IDS).includes(buttonId)) return true;
  if (buttonId.startsWith('btn_cold_')) return true;
  if (messageObj.type === 'button' || buttonId) {
    const normalized = String(text || buttonId || '').toLowerCase();
    if (
      /\b(share\s+location|details\s+not\s+mine|not\s+mine|edit\s+all\s+details)\b/i.test(normalized) ||
      /^🩸?\s*blood\s*group$/i.test(normalized.trim())
    ) {
      return true;
    }
  }
  return false;
}

/**
 * Handles all isolated Cold-Outreach button taps & sequential collection steps.
 */
async function handleColdOutreachTurn({ sessionKey, phoneE164, state, slots = {}, text = '', buttonId = '', messageObj = {} }) {
  const isLocation = messageObj.type === 'location' || Boolean(messageObj.location);
  const trimmed = String(text || '').trim();
  const norm = String(trimmed || buttonId || '').trim();

  // Direct Edit All Details shortcut anytime
  if (buttonId === COLD_BUTTON_IDS.EDIT_PORTAL || /\bedit\s+all\s+details\b/i.test(norm)) {
    await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_role', slots: {} });
    return buildEditPortalInstructionsPayload();
  }

  // Trigger Option 1: [📍 Share Location] -> Ask Location -> ALWAYS ask Blood Group next -> Ask DOB/Gender if missing!
  if (
    buttonId === COLD_BUTTON_IDS.SHARE_LOC ||
    ((messageObj.type === 'button' || messageObj.type === 'interactive') && /\bshare\s+location\b/i.test(norm))
  ) {
    const coldProfile = await loadColdProfileSnapshot(phoneE164, slots);
    await saveSession({
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'cold_awaiting_location',
      slots: { coldProfile, mode: 'share_location', forceAskBloodGroup: true },
    });
    return {
      text:
        `📍 *Step 1 of 2 — Share Your Current Location*\n━━━━━━━━━━━━━━━━━━━━\n` +
        `Please send your *WhatsApp Location Pin* (tap *📎 → Location*) OR type your *Area, City, or 6-digit Pincode* *(e.g. Madhapur, Hyderabad or 500081)*:`,
    };
  }

  // Trigger Option 2: [🩸 Blood Group] -> Ask Blood Group -> Ask Location -> Ask DOB/Gender if missing!
  if (
    buttonId === COLD_BUTTON_IDS.BLOOD_GROUP ||
    ((messageObj.type === 'button' || messageObj.type === 'interactive') && /^🩸?\s*blood\s*group$/i.test(norm))
  ) {
    const coldProfile = await loadColdProfileSnapshot(phoneE164, slots);
    await saveSession({
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'cold_awaiting_blood_group',
      slots: { coldProfile, mode: 'blood_group_first', forceAskBloodGroup: false },
    });
    return buildColdBloodGroupList(
      `🩸 *Step 1 of 2 — Confirm Your Blood Group*\n━━━━━━━━━━━━━━━━━━━━\n` +
      `Please select your accurate *Blood Group* from the list below (or type e.g. *O+*, *B+*):`
    );
  }

  // Trigger Option 3: [✏️ Details Not Mine] -> Wipe wrong pre-loaded fields -> Ask from scratch!
  if (
    buttonId === COLD_BUTTON_IDS.NOT_MINE ||
    ((messageObj.type === 'button' || messageObj.type === 'interactive') && /\bdetails\s+not\s+mine|not\s+mine\b/i.test(norm))
  ) {
    await saveSession({
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'cold_scratch_name',
      slots: {
        coldProfile: { phone: phoneE164, dobMissing: true, genderMissing: true, bloodGroupMissing: true },
        mode: 'from_scratch',
        forceAskBloodGroup: false,
      },
    });
    return {
      text:
        `✏️ *Let's Set Up Your Accurate Details* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
        `No problem — we cleared those mismatched details.\n\n` +
        `*Step 1 of 5:* What is your *Full Name*?`,
    };
  }

  // State: cold_scratch_name
  if (state === 'cold_scratch_name') {
    const fullName = cleanSpokenName(trimmed).replace(/\s+/g, ' ').trim();
    if (fullName.length < 2 || /\d/.test(fullName)) {
      return { text: 'Please reply with your *Full Name* (letters only, e.g. *Ravi Kumar*):' };
    }
    const coldProfile = { ...(slots.coldProfile || {}), name: fullName, phone: phoneE164 };
    await saveSession({
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'cold_scratch_age',
      slots: { ...slots, coldProfile },
    });
    return {
      text:
        `Nice to meet you, *${fullName}*! 🙌\n\n` +
        `*Step 2 of 5:* What is your *Date of Birth* *(DD-MM-YYYY, e.g. 12-06-2004)* or your *Age* *(18–65 yrs)*?`,
    };
  }

  // State: cold_scratch_age (accepts DD-MM-YYYY OR numeric age!)
  if (state === 'cold_scratch_age') {
    const parsedDob = parseDobFlexible(trimmed);
    const numAge = parsedDob ? computeAgeFromDob(parsedDob.iso) : parseNumber(trimmed);
    if (!numAge || numAge < 18 || numAge > 65) {
      return {
        text:
          `For volunteer donor alerts, donors must be aged *18 to 65 years*.\n\n` +
          `Please enter your *Date of Birth (DD-MM-YYYY)* or valid age *(e.g. 12-06-2004 or 22)*:`,
      };
    }
    const coldProfile = {
      ...(slots.coldProfile || {}),
      dobIso: parsedDob ? parsedDob.iso : dobFromAge(numAge),
      dobDisplay: parsedDob ? parsedDob.display : null,
      age: Math.round(numAge),
      dobMissing: false,
    };
    await saveSession({
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'cold_scratch_gender',
      slots: { ...slots, coldProfile },
    });
    return buildColdGenderButtonsPayload(`*Step 3 of 5:* Select your *Gender*:`);
  }

  // State: cold_scratch_gender
  if (state === 'cold_scratch_gender') {
    const g = buttonId.startsWith('btn_cold_gender_')
      ? buttonId.replace('btn_cold_gender_', '')
      : parseGender(trimmed);
    if (!['male', 'female', 'other'].includes(g || '')) {
      return buildColdGenderButtonsPayload('Please tap *Male*, *Female*, or *Other*:');
    }
    const coldProfile = { ...(slots.coldProfile || {}), gender: g, genderMissing: false };
    await saveSession({
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'cold_awaiting_blood_group',
      slots: { ...slots, coldProfile, mode: 'from_scratch' },
    });
    return buildColdBloodGroupList(`*Step 4 of 5:* Choose your *Blood Group* from the list (or type e.g. *O+*, *B-*):`);
  }

  // State: cold_awaiting_blood_group
  if (state === 'cold_awaiting_blood_group') {
    const chosenBg = buttonId.startsWith('btn_cold_bg_')
      ? buttonId.replace('btn_cold_bg_', '')
      : parseBloodGroup(trimmed, false);
    if (!chosenBg || !BLOOD_GROUPS.includes(chosenBg)) {
      return buildColdBloodGroupList('Please pick your *Blood Group* from the list below or type e.g. *O+*, *A-*, *B+*:');
    }
    const coldProfile = {
      ...(slots.coldProfile || {}),
      bloodGroup: chosenBg,
      bloodGroupMissing: false,
    };

    // If Location was already collected (`Share Location` path), ask any missing DOB/Gender before finalizing!
    if (slots.location?.lat && (slots.forceAskBloodGroup || slots.mode === 'share_location')) {
      const nextMissing = await promptNextMissingFieldIfAny({
        sessionKey,
        phoneE164,
        slots,
        coldProfile,
      });
      if (nextMissing) return nextMissing;

      return finalizeColdVerifiedDonor({
        phoneE164,
        sessionKey,
        coldProfile,
        location: slots.location,
      });
    }

    // Otherwise (`Blood Group` path or `Details Not Mine` path), ask Location next!
    const stepLabel = slots.mode === 'from_scratch' ? '*Step 5 of 5*' : '*Step 2 of 2*';
    await saveSession({
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'cold_awaiting_location',
      slots: { ...slots, coldProfile },
    });
    return {
      text:
        `Got it — *${chosenBg}* confirmed! 🩸\n\n` +
        `${stepLabel} — Share your *Current Location*:\n` +
        `• Tap *📎 → Location* on WhatsApp to share your GPS pin, OR\n` +
        `• Type your *Area, City, or 6-digit Pincode* *(e.g. Benz Circle, Vijayawada)*`,
    };
  }

  // State: cold_awaiting_location
  if (state === 'cold_awaiting_location') {
    const loc = isLocation || trimmed.length >= 2
      ? await resolveLocation(messageObj.location, isLocation ? '' : trimmed)
      : { resolved: false };

    if (!loc?.resolved || !Number.isFinite(Number(loc.lat)) || !Number.isFinite(Number(loc.lng))) {
      return {
        text:
          `I couldn't locate *"${trimmed || 'that place'}"* accurately. 📍\n\n` +
          `Please send your *WhatsApp Location Pin* (📎 → Location) or type your *Area, City, or 6-digit Pincode*:`,
      };
    }

    const coldProfile = await loadColdProfileSnapshot(phoneE164, slots);
    const updatedSlots = { ...slots, location: loc };

    // Explicitly requested rule: after Share Location, ALWAYS ask Blood Group next (even if pre-loaded)!
    if (
      slots.forceAskBloodGroup ||
      slots.mode === 'share_location' ||
      coldProfile.bloodGroupMissing ||
      !BLOOD_GROUPS.includes(coldProfile.bloodGroup)
    ) {
      const prevHint = BLOOD_GROUPS.includes(coldProfile.bloodGroup) && !coldProfile.bloodGroupMissing
        ? `*(Listed as ${coldProfile.bloodGroup} — please confirm or select your exact group)*\n\n`
        : '';
      await saveSession({
        sessionKey,
        channel: 'whatsapp',
        phone: phoneE164,
        state: 'cold_awaiting_blood_group',
        slots: { ...updatedSlots, coldProfile, forceAskBloodGroup: true },
      });
      return buildColdBloodGroupList(
        `📍 Location mapped: *${loc.name}* ✅\n\n` +
        `*Step 2 of 2 — Confirm Your Blood Group* 🩸\n` +
        `${prevHint}Tap *Choose Blood Group* below (or type e.g. *O+*, *AB-*):`
      );
    }

    // Check if CSV was missing DOB or Gender (`Blood Group` path) before finalizing!
    const nextMissing = await promptNextMissingFieldIfAny({
      sessionKey,
      phoneE164,
      slots: updatedSlots,
      coldProfile,
    });
    if (nextMissing) return nextMissing;

    return finalizeColdVerifiedDonor({
      phoneE164,
      sessionKey,
      coldProfile,
      location: loc,
    });
  }

  // State: cold_awaiting_dob (for CSV rows where Date of Birth was blank!)
  if (state === 'cold_awaiting_dob') {
    const parsedDob = parseDobFlexible(trimmed);
    const numAge = parsedDob ? computeAgeFromDob(parsedDob.iso) : parseNumber(trimmed);
    if (!numAge || numAge < 10 || numAge > 100) {
      return {
        text: `Please enter a valid *Date of Birth (DD-MM-YYYY, e.g. 12-06-2004)* or your *Age* in years (e.g. *21*):`,
      };
    }

    const coldProfile = {
      ...(slots.coldProfile || {}),
      dobIso: parsedDob ? parsedDob.iso : dobFromAge(numAge),
      dobDisplay: parsedDob ? parsedDob.display : null,
      age: Math.round(numAge),
      dobMissing: false,
    };

    const nextMissing = await promptNextMissingFieldIfAny({
      sessionKey,
      phoneE164,
      slots,
      coldProfile,
    });
    if (nextMissing) return nextMissing;

    return finalizeColdVerifiedDonor({
      phoneE164,
      sessionKey,
      coldProfile,
      location: slots.location,
    });
  }

  // State: cold_awaiting_gender (if CSV Gender was blank!)
  if (state === 'cold_awaiting_gender') {
    const g = buttonId.startsWith('btn_cold_gender_')
      ? buttonId.replace('btn_cold_gender_', '')
      : parseGender(trimmed);
    if (!['male', 'female', 'other'].includes(g || '')) {
      return buildColdGenderButtonsPayload('Please tap *Male*, *Female*, or *Other*:');
    }
    const coldProfile = { ...(slots.coldProfile || {}), gender: g, genderMissing: false };
    return finalizeColdVerifiedDonor({
      phoneE164,
      sessionKey,
      coldProfile,
      location: slots.location,
    });
  }

  return null;
}

module.exports = {
  COLD_BUTTON_IDS,
  COLD_END_BUTTONS,
  parseDobFlexible,
  formatDobDisplay,
  computeAgeFromDob,
  buildColdOutreachText,
  buildColdOutreachInteractivePayload,
  buildEditPortalInstructionsPayload,
  saveColdProfileSnapshot,
  loadColdProfileSnapshot,
  isColdOutreachEvent,
  handleColdOutreachTurn,
};
