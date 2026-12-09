// ============================================================================
// BloodNorms | api/donor-profile.js
// Phone-Verified (WhatsApp OTP) Self-Service Donor Profile Portal Backend
// Actions: send_otp | verify_otp | save_profile | notify_pause_status | run_5day_checkin | staff_send_otp | staff_verify_otp | staff_check_session
// Syncs all updates directly to Supabase + sends updated summary to WhatsApp
// ============================================================================

'use strict';

const crypto = require('crypto');
const { sbFetch, getSession, saveSession } = require('./_lib/supabase');
const { toE164, toWhatsAppDigits, last10 } = require('./_lib/phone');
const { resolveLocation } = require('./_lib/geo');
const { sendWhatsAppMessage } = require('./whatsapp-sender');
const {
  BLOOD_GROUPS,
  TRAVEL_OPTIONS,
  DONOR_SELECT_COLUMNS,
  findDonorByPhone,
  buildExistingDonorMenuPayload,
  buildPauseLifeSaverHeading,
} = require('./_lib/donor-registration');
const {
  recordFiveDayCheckinStamp,
  runPeriodicFiveDayCheckin,
} = require('./_lib/checkin-scheduler');

const PAUSE_NUDGE_COOLDOWN_MS = 12 * 60 * 60 * 1000;

const OTP_TTL_MINUTES = 10;
const TOKEN_TTL_MS = 30 * 60 * 1000;
const STAFF_TOKEN_TTL_MS = 12 * 60 * 60 * 1000;
const OTP_RESEND_COOLDOWN_MS = 25 * 1000;
const MAX_OTP_ATTEMPTS = 5;

const UUID_REGEX = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const OTP_FLOOD_WINDOW_MINUTES = 30;
const OTP_FLOOD_MAX_SENDS = 5;

function isValidUuid(value) {
  return UUID_REGEX.test(String(value || '').trim());
}

function getSigningSecret() {
  return (
    process.env.DONOR_PROFILE_SIGNING_SECRET ||
    process.env.SUPABASE_JWT_SECRET ||
    process.env.SUPABASE_SERVICE_ROLE_KEY ||
    process.env.TWILIO_AUTH_TOKEN ||
    process.env.WHATSAPP_ACCESS_TOKEN ||
    ''
  ).trim();
}

function requireSigningSecret() {
  const secret = getSigningSecret();
  if (!secret) {
    throw new Error('Server signing secret is not configured.');
  }
  return secret;
}

function hashOtp(tail10, otp) {
  return crypto
    .createHmac('sha256', requireSigningSecret())
    .update(`otp|${tail10}|${String(otp).trim()}`)
    .digest('hex');
}

function timingSafeHexEqual(a, b) {
  const bufA = Buffer.from(String(a || ''), 'utf8');
  const bufB = Buffer.from(String(b || ''), 'utf8');
  if (bufA.length === 0 || bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

function signEditToken({ donorId, tail10 }) {
  const secret = requireSigningSecret();
  const payloadObj = {
    donorId: String(donorId),
    tail10: String(tail10),
    exp: Date.now() + TOKEN_TTL_MS,
  };
  const payloadB64 = Buffer.from(JSON.stringify(payloadObj), 'utf8').toString('base64url');
  const sig = crypto
    .createHmac('sha256', secret)
    .update(`tok|${payloadB64}`)
    .digest('base64url');
  return `${payloadB64}.${sig}`;
}

function verifyEditToken(token) {
  const secret = getSigningSecret();
  if (!secret) return null;
  const parts = String(token || '').split('.');
  if (parts.length !== 2) return null;
  const [payloadB64, sig] = parts;
  const expectedSig = crypto
    .createHmac('sha256', secret)
    .update(`tok|${payloadB64}`)
    .digest('base64url');
  if (!timingSafeHexEqual(sig, expectedSig)) return null;
  try {
    const parsed = JSON.parse(Buffer.from(payloadB64, 'base64url').toString('utf8'));
    if (!parsed?.donorId || !parsed?.tail10 || Number(parsed.exp) < Date.now()) {
      return null;
    }
    return parsed;
  } catch (_) {
    return null;
  }
}

function getAuthorizedStaffRoleForPhone(tail10) {
  const cleanTail = last10(tail10);
  if (!cleanTail || cleanTail.length !== 10) return null;

  const adminListRaw = [
    process.env.ADMIN_PHONES || '',
    process.env.EMERGENCY_HELPLINE_PHONE || '',
  ].join(',');
  const adminTails = new Set(
    adminListRaw
      .split(/[,;\s]+/)
      .map((s) => last10(s))
      .filter((t) => t && t.length === 10)
  );
  if (adminTails.has(cleanTail)) return 'admin';

  const bankRaw = String(process.env.BANK_STAFF_PHONES || '');
  const bankTails = new Set(
    bankRaw
      .split(/[,;\s]+/)
      .map((s) => last10(s))
      .filter((t) => t && t.length === 10)
  );
  if (bankTails.has(cleanTail)) return 'bank_staff';

  return null;
}

function signStaffToken({ tail10, role }) {
  const secret = requireSigningSecret();
  const payloadObj = {
    scope: 'staff_console',
    tail10: String(tail10),
    role: String(role),
    exp: Date.now() + STAFF_TOKEN_TTL_MS,
  };
  const payloadB64 = Buffer.from(JSON.stringify(payloadObj), 'utf8').toString('base64url');
  const sig = crypto
    .createHmac('sha256', secret)
    .update(`stafftok|${payloadB64}`)
    .digest('base64url');
  return `${payloadB64}.${sig}`;
}

function verifyStaffToken(token) {
  const secret = getSigningSecret();
  if (!secret) return null;
  const parts = String(token || '').split('.');
  if (parts.length !== 2) return null;
  const [payloadB64, sig] = parts;
  const expectedSig = crypto
    .createHmac('sha256', secret)
    .update(`stafftok|${payloadB64}`)
    .digest('base64url');
  if (!timingSafeHexEqual(sig, expectedSig)) return null;
  try {
    const data = JSON.parse(Buffer.from(payloadB64, 'base64url').toString('utf8'));
    if (
      data?.scope !== 'staff_console' ||
      !['admin', 'bank_staff'].includes(data?.role) ||
      !data?.tail10 ||
      Number(data.exp) < Date.now()
    ) {
      return null;
    }
    return data;
  } catch (_) {
    return null;
  }
}

function computeAgeFromDob(dob) {
  if (!dob) return 24;
  const parsed = new Date(dob);
  if (Number.isNaN(parsed.getTime())) return 24;
  const age = Math.floor((Date.now() - parsed.getTime()) / (365.25 * 24 * 60 * 60 * 1000));
  return age >= 18 && age <= 65 ? age : 24;
}

function sanitizeDonorForWeb(donor) {
  const locRow =
    donor.donor_location_row ||
    (Array.isArray(donor.donor_location) ? donor.donor_location[0] : donor.donor_location) ||
    {};
  return {
    id: donor.id,
    full_name: donor.full_name || donor.first_name || '',
    first_name: donor.first_name || '',
    phone: donor.phone || '',
    whatsapp_number: donor.whatsapp_number || '',
    email: donor.email || '',
    dob: donor.dob || '',
    age: computeAgeFromDob(donor.dob),
    gender: donor.gender || 'male',
    weight_kg: Number(donor.weight_kg) || 60,
    blood_group: donor.blood_group || 'O+',
    platelets_ok: Boolean(donor.platelets_ok),
    area: (locRow.area || donor.area || '').trim(),
    city: (locRow.city || donor.city || '').trim(),
    home_lat: locRow.home_lat ?? null,
    home_lng: locRow.home_lng ?? null,
    travel_radius_km: Number(locRow.max_travel_km || donor.travel_radius_km || donor.max_travel_km) || 10,
    is_away: Boolean(donor.is_away),
    state: donor.state || 'active',
    donations_count: Number(donor.donations_count) || 0,
    last_donation_date: donor.last_donation_date || null,
  };
}

function buildChangedSummary(before, after) {
  const changed = [];
  if ((before.full_name || '') !== (after.full_name || '')) changed.push('Name');
  if ((before.blood_group || '') !== (after.blood_group || '')) changed.push('Blood Group');
  if ((before.gender || '') !== (after.gender || '')) changed.push('Gender');
  if (computeAgeFromDob(before.dob) !== computeAgeFromDob(after.dob)) changed.push('Age');
  if (Math.round(Number(before.weight_kg) || 0) !== Math.round(Number(after.weight_kg) || 0)) {
    changed.push('Weight');
  }
  if ((before.email || '') !== (after.email || '')) changed.push('Email');
  if (Boolean(before.platelets_ok) !== Boolean(after.platelets_ok)) changed.push('Platelets');
  if ((before.area || '') !== (after.area || '') || (before.city || '') !== (after.city || '')) {
    changed.push('Location');
  }
  if (Number(before.travel_radius_km || 10) !== Number(after.travel_radius_km || 10)) {
    changed.push('Travel Radius');
  }
  if (Boolean(before.is_away) !== Boolean(after.is_away)) changed.push('Alert Availability');
  return changed;
}

async function checkAndTrackOtpFlood(scope, tail10, phoneE164) {
  const floodKey = `otp_flood:${scope}:${tail10}`;
  const cutoff = Date.now() - OTP_FLOOD_WINDOW_MINUTES * 60 * 1000;
  const prev = await getSession(floodKey);
  const recent = Array.isArray(prev?.slots?.timestamps)
    ? prev.slots.timestamps.filter((t) => Number(t) > cutoff)
    : [];
  if (recent.length >= OTP_FLOOD_MAX_SENDS) {
    return false;
  }
  await saveSession({
    sessionKey: floodKey,
    channel: 'whatsapp',
    phone: phoneE164,
    state: 'otp_rate_window',
    slots: { timestamps: [...recent, Date.now()] },
    ttlMinutes: OTP_FLOOD_WINDOW_MINUTES,
  }).catch(() => {});
  return true;
}

async function handleSendOtp({ phone }) {
  if (!getSigningSecret()) {
    return { status: 503, body: { ok: false, error: 'OTP verification service is temporarily unconfigured.' } };
  }
  const tail10 = last10(phone);
  if (!tail10 || !/^[6-9]\d{9}$/.test(tail10)) {
    return { status: 400, body: { ok: false, error: 'Please enter a valid 10-digit Indian mobile number.' } };
  }

  const donor = await findDonorByPhone(tail10);
  if (!donor) {
    return {
      status: 404,
      body: {
        ok: false,
        error: 'No registered donor profile was found for this number. Send "Hi" on WhatsApp to register first!',
      },
    };
  }

  const otpSessionKey = `otp_edit:${tail10}`;
  const existingOtp = await getSession(otpSessionKey);
  if (existingOtp?.slots?.sentAt && Date.now() - Number(existingOtp.slots.sentAt) < OTP_RESEND_COOLDOWN_MS) {
    return {
      status: 429,
      body: { ok: false, error: 'OTP already sent moments ago. Please check WhatsApp or wait 25 seconds.' },
    };
  }

  const phoneE164 = toE164(tail10);
  const allowedByFloodCap = await checkAndTrackOtpFlood('edit', tail10, phoneE164);
  if (!allowedByFloodCap) {
    return {
      status: 429,
      body: { ok: false, error: 'Too many OTP requests. Please try again after 30 minutes.' },
    };
  }

  const otp = String(crypto.randomInt(100000, 1000000));
  const otpHash = hashOtp(tail10, otp);

  const otpSaveRes = await saveSession({
    sessionKey: otpSessionKey,
    channel: 'whatsapp',
    phone: phoneE164,
    state: 'otp_pending',
    slots: {
      otpHash,
      donorId: donor.id,
      attempts: 0,
      sentAt: Date.now(),
    },
    ttlMinutes: OTP_TTL_MINUTES,
  });

  if (!otpSaveRes?.ok) {
    return {
      status: 500,
      body: { ok: false, error: 'Temporary error creating OTP session. Please try again.' },
    };
  }

  const waTarget = toWhatsAppDigits(donor.whatsapp_number || donor.phone || phoneE164);
  const firstName = donor.first_name || donor.full_name || 'Donor';
  const waRes = await sendWhatsAppMessage(waTarget, {
    text:
      `🔐 *BloodNorms Verification Code* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
      `Hi *${firstName}*, your 6-digit OTP to verify your number and edit your donor details is:\n\n` +
      `👉 *${otp}*\n\n` +
      `Valid for *${OTP_TTL_MINUTES} minutes*. Never share this code with anyone.`,
    eventType: 'donor_profile_otp',
  });

  if (!waRes?.ok) {
    if (waRes?.errorCode === 131047 || waRes?.errorCode === 131026) {
      return {
        status: 400,
        body: {
          ok: false,
          code: 'whatsapp_window_closed',
          error:
            'Please send "Hi" once to BloodNorms on WhatsApp (+91 90524 93747) to activate OTP messages, then tap Send OTP again.',
        },
      };
    }
    return {
      status: 502,
      body: {
        ok: false,
        error: waRes?.error || 'Could not deliver OTP on WhatsApp right now. Please try again.',
      },
    };
  }

  return {
    status: 200,
    body: {
      ok: true,
      message: '6-digit verification code sent to your WhatsApp!',
      maskedPhone: `+91••••${tail10.slice(-4)}`,
    },
  };
}

async function handleVerifyOtp({ phone, otp }) {
  if (!getSigningSecret()) {
    return { status: 503, body: { ok: false, error: 'OTP verification service is temporarily unconfigured.' } };
  }
  const tail10 = last10(phone);
  const cleanOtp = String(otp || '').trim();
  if (!tail10 || !/^[6-9]\d{9}$/.test(tail10)) {
    return { status: 400, body: { ok: false, error: 'Enter a valid 10-digit mobile number.' } };
  }
  if (!/^\d{6}$/.test(cleanOtp)) {
    return { status: 400, body: { ok: false, error: 'Enter the exact 6-digit OTP received on WhatsApp.' } };
  }

  const otpSessionKey = `otp_edit:${tail10}`;
  const sess = await getSession(otpSessionKey);
  if (!sess?.slots?.otpHash) {
    return { status: 401, body: { ok: false, error: 'OTP expired or not requested. Please request a fresh code.' } };
  }

  const attempts = Number(sess.slots.attempts || 0);
  if (attempts >= MAX_OTP_ATTEMPTS) {
    return { status: 429, body: { ok: false, error: 'Too many invalid attempts. Please request a new OTP.' } };
  }

  const expectedHash = hashOtp(tail10, cleanOtp);
  if (!timingSafeHexEqual(sess.slots.otpHash, expectedHash)) {
    await saveSession({
      sessionKey: otpSessionKey,
      channel: 'whatsapp',
      phone: toE164(tail10),
      state: 'otp_pending',
      slots: { ...sess.slots, attempts: attempts + 1 },
      ttlMinutes: OTP_TTL_MINUTES,
    });
    const left = Math.max(0, MAX_OTP_ATTEMPTS - (attempts + 1));
    return {
      status: 401,
      body: { ok: false, error: `Incorrect OTP. ${left} attempt(s) remaining.` },
    };
  }

  const [donor] = await Promise.all([
    findDonorByPhone(tail10),
    sbFetch(`/rest/v1/inbound_sessions?session_key=eq.${encodeURIComponent(otpSessionKey)}`, {
      method: 'DELETE',
      headers: { Prefer: 'return=minimal' },
    }).catch(() => {}),
  ]);

  if (!donor) {
    return { status: 404, body: { ok: false, error: 'Donor record no longer exists.' } };
  }

  const token = signEditToken({ donorId: donor.id, tail10 });
  return {
    status: 200,
    body: {
      ok: true,
      token,
      donor: sanitizeDonorForWeb(donor),
    },
  };
}

async function handleSaveProfile({ token, updates = {} }) {
  const verified = verifyEditToken(token);
  if (!verified) {
    return { status: 401, body: { ok: false, error: 'Verification session expired. Please verify your number again.' } };
  }

  const currentDonor = await findDonorByPhone(verified.tail10);
  if (!currentDonor || currentDonor.id !== verified.donorId) {
    return { status: 404, body: { ok: false, error: 'Verified donor profile could not be loaded.' } };
  }

  const fullName = String(updates.full_name ?? currentDonor.full_name ?? '').replace(/\s+/g, ' ').trim();
  if (fullName.length < 2 || fullName.length > 100) {
    return { status: 400, body: { ok: false, error: 'Full Name must be between 2 and 100 characters.' } };
  }
  const firstName = fullName.split(/\s+/)[0] || fullName;

  const bloodGroup = String(updates.blood_group ?? currentDonor.blood_group ?? '').trim().toUpperCase();
  if (!BLOOD_GROUPS.includes(bloodGroup)) {
    return { status: 400, body: { ok: false, error: 'Please select a valid Blood Group (e.g. O+, B+, AB-).' } };
  }

  const gender = String(updates.gender ?? currentDonor.gender ?? 'male').trim().toLowerCase();
  if (!['male', 'female', 'other'].includes(gender)) {
    return { status: 400, body: { ok: false, error: 'Gender must be male, female, or other.' } };
  }

  const ageNum = Number(updates.age ?? computeAgeFromDob(currentDonor.dob));
  if (!Number.isFinite(ageNum) || ageNum < 18 || ageNum > 65) {
    return { status: 400, body: { ok: false, error: 'Donor age must be between 18 and 65 years.' } };
  }
  const ageInt = Math.round(ageNum);
  const currentAge = computeAgeFromDob(currentDonor.dob);
  const dob =
    updates.age !== undefined && ageInt !== currentAge
      ? `${new Date().getFullYear() - ageInt}-01-15`
      : currentDonor.dob || `${new Date().getFullYear() - ageInt}-01-15`;

  const weightNum = Number(updates.weight_kg ?? currentDonor.weight_kg ?? 60);
  if (!Number.isFinite(weightNum) || weightNum < 45 || weightNum > 220) {
    return { status: 400, body: { ok: false, error: 'Donor weight must be between 45 and 220 kg.' } };
  }

  const rawEmail = updates.email !== undefined ? String(updates.email || '').trim() : (currentDonor.email || '');
  if (rawEmail && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(rawEmail)) {
    return { status: 400, body: { ok: false, error: 'Please enter a valid email address or leave it blank.' } };
  }

  const plateletsOk =
    updates.platelets_ok !== undefined ? Boolean(updates.platelets_ok) : Boolean(currentDonor.platelets_ok);
  const isAway = updates.is_away !== undefined ? Boolean(updates.is_away) : Boolean(currentDonor.is_away);

  const requestedRadius = Number(
    updates.travel_radius_km ?? currentDonor.travel_radius_km ?? currentDonor.max_travel_km ?? 10
  );
  const travelKm = TRAVEL_OPTIONS.reduce((prev, curr) =>
    Math.abs(curr - requestedRadius) < Math.abs(prev - requestedRadius) ? curr : prev
  );

  const curLoc = currentDonor.donor_location_row || {};
  const newAreaInput = String(updates.area ?? curLoc.area ?? currentDonor.area ?? '').trim();
  const newCityInput = String(updates.city ?? curLoc.city ?? currentDonor.city ?? '').trim();

  let resolvedLat = updates.home_lat !== undefined && Number.isFinite(Number(updates.home_lat))
    ? Number(updates.home_lat)
    : curLoc.home_lat ?? null;
  let resolvedLng = updates.home_lng !== undefined && Number.isFinite(Number(updates.home_lng))
    ? Number(updates.home_lng)
    : curLoc.home_lng ?? null;
  let finalArea = newAreaInput;
  let finalCity = newCityInput;

  const locationTextChanged =
    newAreaInput !== (curLoc.area || currentDonor.area || '').trim() ||
    newCityInput !== (curLoc.city || currentDonor.city || '').trim();

  if (locationTextChanged || !Number.isFinite(Number(resolvedLat)) || !Number.isFinite(Number(resolvedLng))) {
    const queryStr = [newAreaInput, newCityInput].filter(Boolean).join(', ');
    if (queryStr.length >= 2) {
      const loc = await resolveLocation(null, queryStr);
      if (!loc?.resolved || !Number.isFinite(Number(loc.lat)) || !Number.isFinite(Number(loc.lng))) {
        return {
          status: 400,
          body: {
            ok: false,
            error: `Could not locate "${queryStr}" accurately. Please include your City or 6-digit Pincode.`,
          },
        };
      }
      resolvedLat = Number(loc.lat);
      resolvedLng = Number(loc.lng);
      finalArea = newAreaInput || loc.area || loc.city || queryStr;
      finalCity = newCityInput || loc.city || loc.name;
    }
  }

  const nowIso = new Date().toISOString();
  const donorPatchBody = {
    full_name: fullName,
    first_name: firstName,
    blood_group: bloodGroup,
    gender,
    dob,
    weight_kg: Math.round(weightNum * 10) / 10,
    email: rawEmail || null,
    platelets_ok: plateletsOk,
    is_away: isAway,
    state: isAway ? 'paused' : 'active',
    away_reason: isAway ? (currentDonor.away_reason || 'donor_paused_web') : null,
    travel_radius_km: travelKm,
    max_travel_km: travelKm,
    city: finalCity || currentDonor.city || 'India',
    area: finalArea || currentDonor.area || '',
    updated_at: nowIso,
  };

  const dbOps = [
    sbFetch(`/rest/v1/donors?id=eq.${encodeURIComponent(currentDonor.id)}&select=*`, {
      method: 'PATCH',
      headers: { Prefer: 'return=representation' },
      body: donorPatchBody,
    }),
  ];

  if (Number.isFinite(Number(resolvedLat)) && Number.isFinite(Number(resolvedLng))) {
    dbOps.push(
      sbFetch('/rest/v1/donor_location?on_conflict=donor_id', {
        method: 'POST',
        headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
        body: {
          donor_id: currentDonor.id,
          home_lat: Number(resolvedLat),
          home_lng: Number(resolvedLng),
          area: donorPatchBody.area,
          city: donorPatchBody.city,
          max_travel_km: travelKm,
        },
      })
    );
  }

  const [donorPatchRes, locUpsertRes] = await Promise.all(dbOps);
  if (!donorPatchRes.ok || (locUpsertRes && !locUpsertRes.ok)) {
    return {
      status: 500,
      body: { ok: false, error: 'Failed to save changes to Supabase. Please try again.' },
    };
  }

  const updatedDonor = {
    ...(donorPatchRes.data?.[0] || { ...currentDonor, ...donorPatchBody }),
    donor_location_row: Number.isFinite(Number(resolvedLat))
      ? {
          home_lat: Number(resolvedLat),
          home_lng: Number(resolvedLng),
          area: donorPatchBody.area,
          city: donorPatchBody.city,
          max_travel_km: travelKm,
        }
      : curLoc,
  };

  const changedFields = buildChangedSummary(
    sanitizeDonorForWeb(currentDonor),
    sanitizeDonorForWeb(updatedDonor)
  );
  const justPaused = !Boolean(currentDonor.is_away) && isAway;
  const justResumed = Boolean(currentDonor.is_away) && !isAway;

  let changedHeadline;
  if (justPaused) {
    changedHeadline = buildPauseLifeSaverHeading(updatedDonor, { source: 'web_edit' });
  } else if (justResumed) {
    changedHeadline =
      '▶️ *WELCOME BACK — BACK ON DUTY TO SAVE LIVES!* ❤️🩸\nThank you for reactivating your alerts so nearby emergency patients can reach you!';
  } else if (changedFields.length > 0) {
    changedHeadline = `✅ *PROFILE SAVED & UPDATED!* 📝🩸\nUpdated: *${changedFields.join(', ')}*`;
  } else {
    changedHeadline = '✅ *YOUR DONOR PROFILE DETAILS ARE CONFIRMED!* 📝🩸';
  }

  const waPayload = buildExistingDonorMenuPayload(updatedDonor, { heading: changedHeadline });
  const phoneE164 = toE164(updatedDonor.phone || verified.tail10);

  const [waRes] = await Promise.all([
    sendWhatsAppMessage(
      toWhatsAppDigits(updatedDonor.whatsapp_number || updatedDonor.phone || verified.tail10),
      { ...waPayload, eventType: 'donor_profile_web_updated' }
    ),
    saveSession({
      sessionKey: `wa:${phoneE164}`,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'awaiting_role',
      slots: {},
    }).catch(() => {}),
    recordFiveDayCheckinStamp(phoneE164, 'profile_updated'),
  ]);

  return {
    status: 200,
    body: {
      ok: true,
      donor: sanitizeDonorForWeb(updatedDonor),
      changedFields,
      whatsappNotified: Boolean(waRes?.ok),
    },
  };
}

/**
 * Safely sends a WhatsApp encouragement & "Resume Alerts" nudge when a donor pauses
 * from the Flutter app or preference sheet. Verified directly against Supabase row state
 * with DPDP STOP check and 12h rate-limit cooldown to prevent external spam.
 */
async function handleNotifyPauseStatus({ donorId, pauseDays }) {
  const cleanId = String(donorId || '').trim();
  if (!isValidUuid(cleanId)) {
    return { status: 400, body: { ok: false, error: 'Valid donorId is required.' } };
  }

  const res = await sbFetch(
    `/rest/v1/donors?id=eq.${encodeURIComponent(cleanId)}&select=${DONOR_SELECT_COLUMNS}&limit=1`
  );
  const row = res.ok && Array.isArray(res.data) && res.data.length > 0 ? res.data[0] : null;
  if (!row) {
    return { status: 404, body: { ok: false, error: 'Donor record not found.' } };
  }

  const isPaused = Boolean(row.is_away) || String(row.state || '').toLowerCase() === 'paused';
  if (!isPaused) {
    return { status: 200, body: { ok: true, skipped: 'donor_active', whatsappNotified: false } };
  }
  if (String(row.away_reason || '').toLowerCase() === 'whatsapp_stop') {
    return { status: 200, body: { ok: true, skipped: 'dpdp_opted_out', whatsappNotified: false } };
  }

  const nudgeKey = `pause_nudge:${row.id}`;
  const prev = await getSession(nudgeKey);
  const lastSentAt = Number(prev?.slots?.sentAt || 0);
  if (lastSentAt > 0 && Date.now() - lastSentAt < PAUSE_NUDGE_COOLDOWN_MS) {
    return { status: 200, body: { ok: true, skipped: 'cooldown', whatsappNotified: false } };
  }

  const locRow = Array.isArray(row.donor_location) ? row.donor_location[0] || null : row.donor_location || null;
  const donorWithLoc = { ...row, is_away: true, donor_location_row: locRow };
  const waDigits = toWhatsAppDigits(row.whatsapp_number || row.phone);
  if (!waDigits) {
    return { status: 200, body: { ok: false, error: 'Donor has no valid WhatsApp phone.', whatsappNotified: false } };
  }

  const heading = buildPauseLifeSaverHeading(donorWithLoc, { pauseDays, source: 'flutter_app' });
  const payload = buildExistingDonorMenuPayload(donorWithLoc, { heading });
  const [waRes] = await Promise.all([
    sendWhatsAppMessage(waDigits, { ...payload, eventType: 'donor_pause_lifesaver_nudge' }),
    saveSession({
      sessionKey: nudgeKey,
      channel: 'whatsapp',
      phone: toE164(row.phone || row.whatsapp_number || waDigits),
      state: 'pause_nudge_sent',
      slots: { sentAt: Date.now(), pauseDays: Number(pauseDays) || null },
      ttlMinutes: 12 * 60,
    }).catch(() => {}),
  ]);

  return {
    status: 200,
    body: {
      ok: true,
      whatsappNotified: Boolean(waRes?.ok),
      errorCode: waRes?.errorCode || null,
    },
  };
}

async function handleStaffSendOtp({ phone }) {
  if (!getSigningSecret()) {
    return { status: 503, body: { ok: false, error: 'Staff authentication service is temporarily unconfigured.' } };
  }
  const tail10 = last10(phone);
  if (!tail10 || !/^[6-9]\d{9}$/.test(tail10)) {
    return { status: 400, body: { ok: false, error: 'Enter a valid 10-digit authorized mobile number.' } };
  }

  const staffRole = getAuthorizedStaffRoleForPhone(tail10);
  if (!staffRole) {
    return {
      status: 403,
      body: {
        ok: false,
        error: 'Access denied. This number is not authorized for BloodNorms staff or admin consoles.',
      },
    };
  }

  const otpSessionKey = `otp_staff:${tail10}`;
  const existingOtp = await getSession(otpSessionKey);
  if (existingOtp?.slots?.sentAt && Date.now() - Number(existingOtp.slots.sentAt) < OTP_RESEND_COOLDOWN_MS) {
    return {
      status: 429,
      body: { ok: false, error: 'Staff OTP sent moments ago. Please wait 25 seconds before retrying.' },
    };
  }

  const phoneE164 = toE164(tail10);
  const allowedByFloodCap = await checkAndTrackOtpFlood('staff', tail10, phoneE164);
  if (!allowedByFloodCap) {
    return {
      status: 429,
      body: { ok: false, error: 'Too many OTP requests. Please try again after 30 minutes.' },
    };
  }

  const otp = String(crypto.randomInt(100000, 1000000));
  const otpHash = hashOtp(`staff|${tail10}`, otp);

  const saveRes = await saveSession({
    sessionKey: otpSessionKey,
    channel: 'whatsapp',
    phone: phoneE164,
    state: 'staff_otp_pending',
    slots: { otpHash, role: staffRole, attempts: 0, sentAt: Date.now() },
    ttlMinutes: OTP_TTL_MINUTES,
  });
  if (!saveRes?.ok) {
    return { status: 500, body: { ok: false, error: 'Temporary error creating staff OTP session.' } };
  }

  const waRes = await sendWhatsAppMessage(toWhatsAppDigits(phoneE164), {
    text:
      `🛡️ *BloodNorms Staff Console Access OTP*\n━━━━━━━━━━━━━━━━━━━━\n` +
      `Role: *${staffRole === 'admin' ? 'Super Admin' : 'Blood Bank Staff'}*\n` +
      `One-time verification code:\n\n` +
      `👉 *${otp}*\n\n` +
      `Valid for *${OTP_TTL_MINUTES} minutes*. Never share this code with anyone.`,
    eventType: 'staff_console_otp',
  });

  if (!waRes?.ok) {
    if (waRes?.errorCode === 131047 || waRes?.errorCode === 131026) {
      return {
        status: 400,
        body: {
          ok: false,
          code: 'whatsapp_window_closed',
          error: 'Send "Hi" once from your authorized number to BloodNorms WhatsApp (+91 90524 93747), then retry.',
        },
      };
    }
    return {
      status: 502,
      body: { ok: false, error: waRes?.error || 'Could not deliver staff OTP on WhatsApp right now.' },
    };
  }

  return {
    status: 200,
    body: {
      ok: true,
      role: staffRole,
      maskedPhone: `+91••••${tail10.slice(-4)}`,
      message: '6-digit staff access OTP sent to your WhatsApp!',
    },
  };
}

async function handleStaffVerifyOtp({ phone, otp }) {
  if (!getSigningSecret()) {
    return { status: 503, body: { ok: false, error: 'Staff authentication service is temporarily unconfigured.' } };
  }
  const tail10 = last10(phone);
  const cleanOtp = String(otp || '').trim();
  if (!tail10 || !/^[6-9]\d{9}$/.test(tail10)) {
    return { status: 400, body: { ok: false, error: 'Enter a valid 10-digit authorized mobile number.' } };
  }
  if (!/^\d{6}$/.test(cleanOtp)) {
    return { status: 400, body: { ok: false, error: 'Enter the exact 6-digit staff OTP from WhatsApp.' } };
  }

  const staffRole = getAuthorizedStaffRoleForPhone(tail10);
  if (!staffRole) {
    return { status: 403, body: { ok: false, error: 'Not authorized for staff/admin console access.' } };
  }

  const otpSessionKey = `otp_staff:${tail10}`;
  const sess = await getSession(otpSessionKey);
  if (!sess?.slots?.otpHash) {
    return { status: 401, body: { ok: false, error: 'Staff OTP expired or not requested. Request a new code.' } };
  }

  const attempts = Number(sess.slots.attempts || 0);
  if (attempts >= MAX_OTP_ATTEMPTS) {
    return { status: 429, body: { ok: false, error: 'Too many invalid attempts. Please request a fresh OTP.' } };
  }

  const expectedHash = hashOtp(`staff|${tail10}`, cleanOtp);
  if (!timingSafeHexEqual(sess.slots.otpHash, expectedHash)) {
    await saveSession({
      sessionKey: otpSessionKey,
      channel: 'whatsapp',
      phone: toE164(tail10),
      state: 'staff_otp_pending',
      slots: { ...sess.slots, attempts: attempts + 1 },
      ttlMinutes: OTP_TTL_MINUTES,
    });
    const left = Math.max(0, MAX_OTP_ATTEMPTS - (attempts + 1));
    return { status: 401, body: { ok: false, error: `Incorrect staff OTP. ${left} attempt(s) remaining.` } };
  }

  await sbFetch(`/rest/v1/inbound_sessions?session_key=eq.${encodeURIComponent(otpSessionKey)}`, {
    method: 'DELETE',
    headers: { Prefer: 'return=minimal' },
  }).catch(() => {});

  const token = signStaffToken({ tail10, role: staffRole });
  return {
    status: 200,
    body: { ok: true, token, role: staffRole },
  };
}

function handleStaffCheckSession({ token, requiredRole = 'bank_staff' }) {
  const verified = verifyStaffToken(token);
  if (!verified) {
    return { status: 401, body: { ok: false, authorized: false, error: 'Staff session missing or expired.' } };
  }
  const activeRole = getAuthorizedStaffRoleForPhone(verified.tail10);
  if (!activeRole) {
    return { status: 401, body: { ok: false, authorized: false, error: 'Staff access has been revoked.' } };
  }
  const hasPermission =
    activeRole === 'admin' ||
    (requiredRole === 'bank_staff' && activeRole === 'bank_staff');
  if (!hasPermission) {
    return { status: 403, body: { ok: false, authorized: false, error: 'Insufficient role permissions.' } };
  }
  return { status: 200, body: { ok: true, authorized: true, role: activeRole } };
}

function isCronAuthorized(req) {
  const cronSecret = (process.env.CRON_SECRET || '').trim();
  const serviceKey = (process.env.SUPABASE_SERVICE_ROLE_KEY || '').trim();
  const allowed = [cronSecret, serviceKey].filter(Boolean);
  if (allowed.length === 0) return false;

  const authHeader = String(req.headers?.authorization || '').replace(/^Bearer\s+/i, '').trim();
  const customHeader = String(req.headers?.['x-cron-secret'] || '').trim();
  const querySecret = String(req.query?.secret || '').trim();
  return allowed.some((secret) =>
    [authHeader, customHeader, querySecret].some((candidate) => candidate && timingSafeHexEqual(candidate, secret))
  );
}

async function handler(req, res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization, X-Cron-Secret');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'DENY');
  res.setHeader('Referrer-Policy', 'strict-origin-when-cross-origin');
  res.setHeader('Cache-Control', 'no-store');

  if (req.method === 'OPTIONS') {
    return res.status(204).end();
  }

  const query = req.query || {};
  const queryAction = String(query.action || '').trim();
  if (req.method === 'GET' && queryAction === 'run_5day_checkin') {
    if (!isCronAuthorized(req)) {
      return res.status(401).json({ ok: false, error: 'Unauthorized cron/scheduler invocation' });
    }
    const result = await runPeriodicFiveDayCheckin({
      batchLimit: Number(query.batchLimit) || 45,
      forceInitial: query.forceInitial === '1' || query.forceInitial === 'true',
      includeNonDonors: query.includeNonDonors !== '0' && query.includeNonDonors !== 'false',
      dryRun: query.dryRun === '1' || query.dryRun === 'true',
    });
    return res.status(200).json(result);
  }

  if (req.method !== 'POST') {
    return res.status(405).json({ ok: false, error: 'Method Not Allowed' });
  }

  try {
    const body = typeof req.body === 'string' ? JSON.parse(req.body || '{}') : req.body || {};
    const action = String(body.action || queryAction || '').trim();

    if (action === 'run_5day_checkin') {
      if (!isCronAuthorized(req)) {
        return res.status(401).json({ ok: false, error: 'Unauthorized scheduler invocation' });
      }
      const result = await runPeriodicFiveDayCheckin({
        batchLimit: Number(body.batchLimit ?? query.batchLimit) || 45,
        forceInitial: Boolean(body.forceInitial),
        includeNonDonors: body.includeNonDonors !== false,
        dryRun: Boolean(body.dryRun),
      });
      return res.status(200).json(result);
    }
    if (action === 'send_otp') {
      const r = await handleSendOtp({ phone: body.phone });
      return res.status(r.status).json(r.body);
    }
    if (action === 'verify_otp') {
      const r = await handleVerifyOtp({ phone: body.phone, otp: body.otp });
      return res.status(r.status).json(r.body);
    }
    if (action === 'save_profile') {
      const r = await handleSaveProfile({ token: body.token, updates: body.updates || {} });
      return res.status(r.status).json(r.body);
    }
    if (action === 'notify_pause_status') {
      const r = await handleNotifyPauseStatus({ donorId: body.donorId, pauseDays: body.pauseDays });
      return res.status(r.status).json(r.body);
    }
    if (action === 'staff_send_otp') {
      const r = await handleStaffSendOtp({ phone: body.phone });
      return res.status(r.status).json(r.body);
    }
    if (action === 'staff_verify_otp') {
      const r = await handleStaffVerifyOtp({ phone: body.phone, otp: body.otp });
      return res.status(r.status).json(r.body);
    }
    if (action === 'staff_check_session') {
      const r = handleStaffCheckSession({ token: body.token, requiredRole: body.requiredRole });
      return res.status(r.status).json(r.body);
    }

    return res.status(400).json({ ok: false, error: `Unknown action "${action}".` });
  } catch (err) {
    console.error('[donor-profile HTTP error]', err);
    return res.status(500).json({ ok: false, error: 'Internal server error' });
  }
}

Object.assign(handler, {
  handleSendOtp,
  handleVerifyOtp,
  handleSaveProfile,
  handleNotifyPauseStatus,
  handleStaffSendOtp,
  handleStaffVerifyOtp,
  handleStaffCheckSession,
  runPeriodicFiveDayCheckin,
  isCronAuthorized,
  signEditToken,
  verifyEditToken,
  signStaffToken,
  verifyStaffToken,
});

module.exports = handler;
