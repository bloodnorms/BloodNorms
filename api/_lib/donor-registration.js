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

const ROLE_MENU_PAYLOAD = {
  text:
    `Namaste! 🙏 Welcome to *BloodNorms* — Emergency Blood Network.\n━━━━━━━━━━━━━━━━━━━━\n` +
    `How can we help you today?\n\n` +
    `1️⃣ *Need Blood* — Find nearest blood banks & alert nearby donors via WhatsApp + Call\n` +
    `2️⃣ *Become a Donor* — Register your profile in 2 minutes to save lives nearby\n\n` +
    `📞 *24x7 Emergency Helpline:* ${process.env.EMERGENCY_HELPLINE_PHONE || '+919849497911'}\n\n` +
    `Tap a button below to begin:`,
  buttons: [
    { id: 'btn_role_need_blood', title: '🩸 Need Blood' },
    { id: 'btn_role_donor', title: '🤝 Become a Donor' },
  ],
};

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

const DONOR_SELECT_COLUMNS =
  'id,full_name,first_name,phone,whatsapp_number,email,dob,gender,weight_kg,blood_group,platelets_ok,health_clear,city,area,travel_radius_km,max_travel_km,donations_count,last_donation_date,state,is_away,away_reason,registered_via,created_at,updated_at,donor_location(home_lat,home_lng,area,city,pincode,max_travel_km)';

function parsePausedUntilFromReason(awayReason) {
  const m = String(awayReason || '').match(/until:(\d{4}-\d{2}-\d{2})/i);
  return m ? m[1] : null;
}

function buildPausedAwayReason(baseReason, pauseDays = null) {
  const cleanBase = String(baseReason || 'donor_paused').split('|')[0] || 'donor_paused';
  const days = Number(pauseDays);
  if (!Number.isFinite(days) || days <= 0) return cleanBase;
  const until = new Date(Date.now() + Math.round(days) * 24 * 60 * 60 * 1000);
  const yyyy = until.getUTCFullYear();
  const mm = String(until.getUTCMonth() + 1).padStart(2, '0');
  const dd = String(until.getUTCDate()).padStart(2, '0');
  return `${cleanBase}|until:${yyyy}-${mm}-${dd}`;
}

/**
 * Looks up an existing registered donor by matching canonical trailing 10 digits across `phone` and `whatsapp_number`
 * (including contiguous E.164/10-digit formats and bulk-imported spaced/dashed numbers like "+91 98765 43210").
 */
async function findDonorByPhone(phone) {
  const tail10 = last10(phone);
  if (!tail10 || tail10.length < 10) return null;
  const p1 = tail10.slice(0, 5);
  const p2 = tail10.slice(5);
  const res = await sbFetch(
    `/rest/v1/donors?or=(phone.ilike.*${tail10}*,whatsapp_number.ilike.*${tail10}*,phone.ilike.*${p1}*${p2}*,whatsapp_number.ilike.*${p1}*${p2}*)&select=${DONOR_SELECT_COLUMNS}&limit=5`
  );
  if (!res.ok || !Array.isArray(res.data) || res.data.length === 0) return null;
  const matched = res.data.find(
    (d) => last10(d.phone) === tail10 || last10(d.whatsapp_number) === tail10
  );
  if (!matched) return null;
  const locRow = Array.isArray(matched.donor_location)
    ? matched.donor_location[0] || null
    : matched.donor_location || null;
  return { ...matched, donor_location_row: locRow };
}

function computeAgeFromDob(dob) {
  if (!dob) return null;
  const parsed = new Date(dob);
  if (Number.isNaN(parsed.getTime())) return null;
  const diffYears = Math.floor((Date.now() - parsed.getTime()) / (365.25 * 24 * 60 * 60 * 1000));
  return diffYears >= 1 && diffYears <= 110 ? diffYears : null;
}

/**
 * Formats a clean WhatsApp summary of a registered donor's profile (gracefully handling optional fields
 * so bulk-imported records and self-registered records both display accurately).
 */
function formatDonorProfileCard(donor, { updated = false, heading = null } = {}) {
  const fullName = donor.full_name || donor.first_name || 'Registered Donor';
  const firstName = donor.first_name || fullName.split(/\s+/)[0] || 'Hero';
  const bg = donor.blood_group || 'Not set';
  const plateletsSuffix = donor.platelets_ok ? ' (+ Platelets)' : '';
  const phoneDisplay = donor.phone || donor.whatsapp_number || 'Registered Number';
  const emailDisplay = donor.email ? `\n📧 *Email:* ${donor.email}` : '';

  const age = computeAgeFromDob(donor.dob);
  const genderLabel = donor.gender
    ? String(donor.gender).charAt(0).toUpperCase() + String(donor.gender).slice(1)
    : null;
  const weightNum = Number(donor.weight_kg);
  const bioParts = [
    age ? `${age} yrs` : null,
    genderLabel,
    Number.isFinite(weightNum) && weightNum >= 35 ? `${Math.round(weightNum)} kg` : null,
  ].filter(Boolean);
  const bioLine = bioParts.length > 0 ? `\n🧬 *Details:* ${bioParts.join(' · ')}` : '';

  const locRow = donor.donor_location_row || (Array.isArray(donor.donor_location) ? donor.donor_location[0] : donor.donor_location);
  const areaVal = (locRow?.area || donor.area || '').trim();
  const cityVal = (locRow?.city || donor.city || '').trim();
  const locationParts = [areaVal, cityVal && cityVal !== areaVal ? cityVal : ''].filter(Boolean);
  const hasLocation = locationParts.length > 0;
  const locationText = hasLocation ? locationParts.join(', ') : 'Not set yet (tap Change Location)';
  const locationLabel = updated ? 'Updated Location' : 'Saved Location';

  const travelKm = Number(locRow?.max_travel_km || donor.travel_radius_km || donor.max_travel_km) || 10;
  const isPaused = Boolean(donor.is_away) || String(donor.state || '').toLowerCase() === 'paused' || donor.health_clear === false;
  let pausedUntilStr = '';
  let pauseExpired = false;
  const rawPausedUntil = donor.paused_until || parsePausedUntilFromReason(donor.away_reason);
  if (isPaused && rawPausedUntil) {
    const pu = new Date(rawPausedUntil);
    if (!Number.isNaN(pu.getTime())) {
      pauseExpired = pu.getTime() < Date.now() - 12 * 60 * 60 * 1000;
      pausedUntilStr = pu.toLocaleDateString('en-IN', {
        day: '2-digit',
        month: 'short',
        year: 'numeric',
        timeZone: 'Asia/Kolkata',
      });
    }
  }
  const statusLine = isPaused
    ? pausedUntilStr && !pauseExpired
      ? `⏸️ *Status:* Paused until ${pausedUntilStr}`
      : '⏸️ *Status:* Paused / Away'
    : '🟢 *Status:* Active (Ready for alerts)';
  const pausedStandbyNudge =
    isPaused && !heading && !updated
      ? pauseExpired
        ? `\n\n❤️ *Your temporary pause ended!* Patients near *${cityVal || 'you'}* need *${bg}* heroes — tap *▶️ Resume Alerts* to help save a life!`
        : `\n\n❤️ *Stay on Standby to Save a Life:* One donation can save up to 3 lives! Tap *▶️ Resume Alerts* whenever you're ready.`
      : '';
  const donationsCount = Number(donor.donations_count) || 0;
  let lastDonationLine = '';
  if (donor.last_donation_date) {
    const ld = new Date(donor.last_donation_date);
    if (!Number.isNaN(ld.getTime())) {
      const ldStr = ld.toLocaleDateString('en-IN', {
        day: '2-digit',
        month: 'short',
        year: 'numeric',
        timeZone: 'Asia/Kolkata',
      });
      const diffDays = Math.floor((Date.now() - ld.getTime()) / (24 * 60 * 60 * 1000));
      if (diffDays <= 90) {
        const nextEligible = new Date(ld.getTime() + 90 * 24 * 60 * 60 * 1000).toLocaleDateString('en-IN', {
          day: '2-digit',
          month: 'short',
          year: 'numeric',
          timeZone: 'Asia/Kolkata',
        });
        lastDonationLine = `\n🗓️ *Last Donation:* ${ldStr} (3-month gap until ${nextEligible})`;
      } else {
        lastDonationLine = `\n🗓️ *Last Donation:* ${ldStr}`;
      }
    }
  }

  const helpline = (process.env.EMERGENCY_HELPLINE_PHONE || '+919849497911').trim();
  const profileBlock =
    `👤 *Name:* ${fullName}\n` +
    `🩸 *Blood Group:* *${bg}*${plateletsSuffix}\n` +
    `📞 *Phone:* ${phoneDisplay}` +
    `${emailDisplay}` +
    `${bioLine}\n` +
    `📍 *${locationLabel}:* *${locationText}*\n` +
    `🚗 *Travel Radius:* ${travelKm} KM\n` +
    `${statusLine}\n` +
    `🏆 *Donations Logged:* ${donationsCount}` +
    `${lastDonationLine}`;

  const editUrl = 'https://bloodnorms.vercel.app/#/donor/edit';
  const editLine = `\n\n✏️ *Edit Name / Blood Group / Gender / Any Detail:*\n👉 ${editUrl}`;

  let fullMessage;
  if (updated) {
    fullMessage =
      `✅ *LOCATION UPDATED SUCCESSFULLY!* 📍🩸\n━━━━━━━━━━━━━━━━━━━━\nHere are your updated donor details:\n\n` +
      `${profileBlock}${editLine}\n\n` +
      `Thank you, *${firstName}*! Emergency alerts will now match this updated location.`;
  } else if (heading) {
    fullMessage =
      `${heading}\n━━━━━━━━━━━━━━━━━━━━\n\n` +
      `${profileBlock}${editLine}\n\n` +
      `Tap a button below to continue:`;
  } else {
    fullMessage =
      `Namaste! 🙏 Welcome to *BloodNorms* — Emergency Blood Network.\n━━━━━━━━━━━━━━━━━━━━\n` +
      `How can we help you today?\n\n` +
      `1️⃣ *Need Blood* — Find nearest blood banks & alert nearby donors via WhatsApp + Call\n` +
      `2️⃣ *Change Location* — Keep your donor location updated for local emergencies\n\n` +
      `📞 *24x7 Emergency Helpline:* ${helpline}\n━━━━━━━━━━━━━━━━━━━━\n` +
      `🩸 *Your Registered Donor Details:*\n` +
      `${profileBlock}${pausedStandbyNudge}${editLine}`;
  }

  // Keep cleanly under Meta WhatsApp interactive body 1024-char limit if bulk data has very long address/email
  if (fullMessage.length > 1000 && emailDisplay) {
    fullMessage = fullMessage.replace(emailDisplay, '');
  }
  return fullMessage.length > 1020 ? `${fullMessage.slice(0, 1017)}...` : fullMessage;
}

/**
 * Shared warm encouragement banner shown whenever a donor pauses emergency alerts
 * across WhatsApp, Web Portal, or the Flutter app.
 */
function buildPauseLifeSaverHeading(donor = {}, options = {}) {
  const firstName = donor.first_name || (donor.full_name || 'Hero').trim().split(/\s+/)[0];
  const bg = donor.blood_group || 'blood';
  const locRow =
    donor.donor_location_row || (Array.isArray(donor.donor_location) ? donor.donor_location[0] : donor.donor_location);
  const areaCity =
    [locRow?.area || donor.area, locRow?.city || donor.city]
      .filter((v, i, arr) => v && arr.indexOf(v) === i)
      .join(', ') || 'your area';
  const daysMatch = String(donor.away_reason || '').match(/paused_(\d+)d/i);
  const days =
    Number(options.pauseDays) > 0
      ? Math.round(Number(options.pauseDays))
      : daysMatch
      ? Number(daysMatch[1])
      : null;
  const durationNote = days ? ` for ${days} days` : '';
  const actionNote =
    options.source === 'web_edit'
      ? `You turned off active alerts${durationNote} in the BloodNorms portal.`
      : options.source === 'flutter_app'
      ? `Your alerts were paused${durationNote} from the BloodNorms app.`
      : `Emergency calls & WhatsApp alerts are paused${durationNote}.`;

  return (
    `⏸️ *Alerts Paused — Stay Ready to Save a Life!* ❤️🩸\n` +
    `Hi *${firstName}*, ${actionNote}\n` +
    `Patients near *${areaCity}* rely on volunteer *${bg}* heroes — *1 donation can save up to 3 lives!* Whenever you're healthy & free, tap *▶️ Resume Alerts* below to get back on standby.`
  );
}

/**
 * Interactive menu shown to already-registered donors (never shows "Become a Donor" again).
 */
function buildExistingDonorMenuPayload(donor, options = {}) {
  const isPaused = Boolean(donor.is_away) || String(donor.state || '').toLowerCase() === 'paused';
  return {
    text: formatDonorProfileCard(donor, options),
    buttons: [
      { id: 'btn_role_need_blood', title: '🩸 Need Blood' },
      { id: 'btn_change_location', title: '📍 Change Location' },
      {
        id: isPaused ? 'btn_resume_alerts' : 'btn_pause_alerts',
        title: isPaused ? '▶️ Resume Alerts' : '⏸️ Pause Alerts',
      },
    ],
  };
}

/**
 * Toggles `public.donors.is_away` (and `away_reason`) for STOP / Pause / Resume commands so
 * opted-out or away donors actually stop receiving automated calls & WhatsApp alerts.
 */
async function setDonorAwayStatus(phone, isAway, reason = null) {
  const donor = await findDonorByPhone(phone);
  if (!donor) return null;
  const nowIso = new Date().toISOString();
  const patchRes = await sbFetch(
    `/rest/v1/donors?id=eq.${encodeURIComponent(donor.id)}&select=${DONOR_SELECT_COLUMNS}`,
    {
      method: 'PATCH',
      headers: { Prefer: 'return=representation' },
      body: {
        is_away: Boolean(isAway),
        state: isAway ? 'paused' : 'active',
        away_reason: isAway ? (reason || 'whatsapp_paused') : null,
        updated_at: nowIso,
      },
    }
  );
  if (patchRes.ok && Array.isArray(patchRes.data) && patchRes.data.length > 0) {
    const row = patchRes.data[0];
    const locRow = Array.isArray(row.donor_location)
      ? row.donor_location[0] || null
      : row.donor_location || null;
    return { ...row, donor_location_row: locRow };
  }
  return {
    ...donor,
    is_away: Boolean(isAway),
    state: isAway ? 'paused' : 'active',
    away_reason: isAway ? (reason || 'whatsapp_paused') : null,
  };
}

/**
 * Updates allowed profile attributes (blood_group or travel_radius_km) for an existing donor
 * cleanly (e.g., correcting an imported spreadsheet typo without re-registering).
 */
async function updateDonorAttributesById(donorId, patchFields, existingDonor = null) {
  if (!donorId || !patchFields) return existingDonor;
  const nowIso = new Date().toISOString();
  const body = { updated_at: nowIso };
  if (patchFields.blood_group && BLOOD_GROUPS.includes(patchFields.blood_group)) {
    body.blood_group = patchFields.blood_group;
  }
  const hasRadius = Number.isFinite(Number(patchFields.travel_radius_km));
  const newRadius = hasRadius
    ? TRAVEL_OPTIONS.reduce((prev, curr) =>
        Math.abs(curr - Number(patchFields.travel_radius_km)) <
        Math.abs(prev - Number(patchFields.travel_radius_km))
          ? curr
          : prev
      )
    : null;
  if (newRadius) {
    body.travel_radius_km = newRadius;
    body.max_travel_km = newRadius;
  }

  const tasks = [
    sbFetch(`/rest/v1/donors?id=eq.${encodeURIComponent(donorId)}&select=${DONOR_SELECT_COLUMNS}`, {
      method: 'PATCH',
      headers: { Prefer: 'return=representation' },
      body,
    }),
  ];
  if (newRadius) {
    tasks.push(
      sbFetch(`/rest/v1/donor_location?donor_id=eq.${encodeURIComponent(donorId)}`, {
        method: 'PATCH',
        headers: { Prefer: 'return=minimal' },
        body: { max_travel_km: newRadius },
      }).catch(() => {})
    );
  }

  const [donorPatchRes] = await Promise.all(tasks);
  if (donorPatchRes.ok && Array.isArray(donorPatchRes.data) && donorPatchRes.data.length > 0) {
    const row = donorPatchRes.data[0];
    const locRow = Array.isArray(row.donor_location)
      ? row.donor_location[0] || null
      : row.donor_location || null;
    return { ...row, donor_location_row: locRow };
  }
  return { ...(existingDonor || {}), ...body };
}

/**
 * Updates both `public.donors` (area, city) and `public.donor_location` (lat, lng, area, city)
 * for an already-registered donor and returns the refreshed merged donor record.
 */
async function updateDonorLocationById(donorId, resolvedLoc, existingDonor = null) {
  if (!donorId || !resolvedLoc?.resolved || !Number.isFinite(Number(resolvedLoc.lat)) || !Number.isFinite(Number(resolvedLoc.lng))) {
    throw new Error('Cannot update donor location without valid resolved coordinates.');
  }
  const newCity = resolvedLoc.city || resolvedLoc.name || existingDonor?.city || 'India';
  const newArea = resolvedLoc.area || resolvedLoc.name || newCity;
  const travelKm = Number(existingDonor?.travel_radius_km || existingDonor?.max_travel_km) || 10;
  const nowIso = new Date().toISOString();

  const [donorPatchRes, locUpsertRes] = await Promise.all([
    sbFetch(`/rest/v1/donors?id=eq.${encodeURIComponent(donorId)}&select=${DONOR_SELECT_COLUMNS}`, {
      method: 'PATCH',
      headers: { Prefer: 'return=representation' },
      body: {
        city: newCity,
        area: newArea,
        updated_at: nowIso,
      },
    }),
    sbFetch('/rest/v1/donor_location?on_conflict=donor_id', {
      method: 'POST',
      headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
      body: {
        donor_id: donorId,
        home_lat: Number(resolvedLoc.lat),
        home_lng: Number(resolvedLoc.lng),
        area: newArea,
        city: newCity,
        max_travel_km: travelKm,
      },
    }),
  ]);

  if (!donorPatchRes.ok || !locUpsertRes.ok) {
    throw new Error(
      `Failed updating donor location (donors=${donorPatchRes.status}, donor_location=${locUpsertRes.status})`
    );
  }

  const patched = donorPatchRes.ok && Array.isArray(donorPatchRes.data) && donorPatchRes.data.length > 0
    ? donorPatchRes.data[0]
    : existingDonor;

  return {
    ...(patched || {}),
    id: donorId,
    city: newCity,
    area: newArea,
    donor_location_row: {
      home_lat: Number(resolvedLoc.lat),
      home_lng: Number(resolvedLoc.lng),
      area: newArea,
      city: newCity,
      max_travel_km: travelKm,
    },
  };
}

/**
 * Starts donor registration on either WhatsApp or natural Voice AI.
 * If the caller is already registered in `public.donors`, skips onboarding and returns their saved profile.
 */
async function startDonorRegistration({ sessionKey, channel, phone, lang = 'en' }) {
  const phoneE164 = toE164(phone);
  const existingDonor = await findDonorByPhone(phoneE164);
  if (existingDonor) {
    if (channel === 'whatsapp') {
      await saveSession({
        sessionKey,
        channel: 'whatsapp',
        phone: phoneE164,
        state: 'awaiting_role',
        slots: {},
        language: lang,
      });
      return buildExistingDonorMenuPayload(existingDonor, {
        heading: 'ℹ️ *You are already registered as a BloodNorms donor!* 🩸',
      });
    }
    return {
      alreadyRegistered: true,
      donor: existingDonor,
      lang,
      nextState: 'awaiting_role',
    };
  }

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
    wordCount <= 6 &&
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
  if (isVoice && cleanText && (!hasQuickAnswer || askedQuestion || wordCount >= 6)) {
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
  TRAVEL_OPTIONS,
  BLOOD_GROUPS,
  DONOR_SELECT_COLUMNS,
  ROLE_MENU_PAYLOAD,
  getHealthQuestionsForGender,
  findDonorByPhone,
  formatDonorProfileCard,
  buildExistingDonorMenuPayload,
  buildPauseLifeSaverHeading,
  parsePausedUntilFromReason,
  buildPausedAwayReason,
  updateDonorLocationById,
  updateDonorAttributesById,
  setDonorAwayStatus,
  startDonorRegistration,
  handleDonorRegistrationTurn,
  persistDonorProfile,
};
