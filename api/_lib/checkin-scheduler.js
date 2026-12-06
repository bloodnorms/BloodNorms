// ============================================================================
// BloodNorms | api/_lib/checkin-scheduler.js
// Automated 5-Day Default "Hi" Check-In Scheduler
// Sends the exact default "Hi" BloodNorms menu + profile/location reminder
// every 5 days so donors keep locations updated & know where to search blood.
// ============================================================================

'use strict';

const { sbFetch, saveSession } = require('./supabase');
const { last10, toE164, toWhatsAppDigits } = require('./phone');
const { sendWhatsAppMessage } = require('../whatsapp-sender');
const {
  DONOR_SELECT_COLUMNS,
  ROLE_MENU_PAYLOAD,
  buildExistingDonorMenuPayload,
} = require('./donor-registration');

const FIVE_DAYS_MS = 5 * 24 * 60 * 60 * 1000;
// 119h threshold ensures daily 10:00 AM IST cron ticks fire reliably every 5th day without drifting to day 6
const CHECKIN_DUE_THRESHOLD_MS = FIVE_DAYS_MS - 60 * 60 * 1000;
const CHECKIN_STAMP_TTL_MINUTES = 90 * 24 * 60;
const MAX_DONOR_SCAN = 5000;
const PAGE_SIZE = 1000;
const SEND_CHUNK_SIZE = 10;

async function recordFiveDayCheckinStamp(phone, source = 'auto_5d', extraSlots = {}) {
  const tail10 = last10(phone);
  if (!tail10 || tail10.length < 10) return null;
  const phoneE164 = toE164(tail10);
  return saveSession({
    sessionKey: `checkin:${tail10}`,
    channel: 'whatsapp',
    phone: phoneE164,
    state: 'checkin_sent',
    slots: {
      sentAt: Date.now(),
      source,
      ...extraSlots,
    },
    ttlMinutes: CHECKIN_STAMP_TTL_MINUTES,
  }).catch(() => null);
}

function buildDonorCheckinPayload(donor) {
  const basePayload = buildExistingDonorMenuPayload(donor);
  const locRow =
    donor.donor_location_row ||
    (Array.isArray(donor.donor_location) ? donor.donor_location[0] : donor.donor_location);
  const firstName =
    donor.first_name ||
    String(donor.full_name || 'Donor')
      .trim()
      .split(/\s+/)[0];
  const bg = donor.blood_group || 'O+';
  const locationText =
    [locRow?.area || donor.area, locRow?.city || donor.city]
      .filter((v, i, arr) => v && arr.indexOf(v) === i)
      .join(', ') || 'Not set yet';
  const helpline = (process.env.EMERGENCY_HELPLINE_PHONE || '+919849497911').trim();
  const templateName = (process.env.WHATSAPP_CHECKIN_TEMPLATE_NAME || '').trim();

  return {
    ...basePayload,
    eventType: 'periodic_5day_hi_checkin',
    ...(templateName
      ? {
          templateFallback: templateName,
          templateLanguage: (process.env.WHATSAPP_CHECKIN_TEMPLATE_LANG || 'en_US').trim(),
          templateParameters: [firstName, bg, locationText, helpline],
        }
      : {}),
  };
}

function buildNonDonorCheckinPayload() {
  const helpline = (process.env.EMERGENCY_HELPLINE_PHONE || '+919849497911').trim();
  const templateName = (
    process.env.WHATSAPP_ROLE_CHECKIN_TEMPLATE_NAME ||
    process.env.WHATSAPP_CHECKIN_TEMPLATE_NAME ||
    ''
  ).trim();

  return {
    ...ROLE_MENU_PAYLOAD,
    eventType: 'periodic_5day_role_checkin',
    ...(templateName
      ? {
          templateFallback: templateName,
          templateLanguage: (process.env.WHATSAPP_CHECKIN_TEMPLATE_LANG || 'en_US').trim(),
          templateParameters: ['Friend', 'your', 'India', helpline],
        }
      : {}),
  };
}

async function fetchAllEligibleDonors() {
  const rows = [];
  for (let offset = 0; offset < MAX_DONOR_SCAN; offset += PAGE_SIZE) {
    const res = await sbFetch(
      `/rest/v1/donors?state=neq.deleted&state=neq.suspended&select=${DONOR_SELECT_COLUMNS}&order=created_at.asc&limit=${PAGE_SIZE}&offset=${offset}`
    );
    if (!res.ok || !Array.isArray(res.data) || res.data.length === 0) break;
    rows.push(...res.data);
    if (res.data.length < PAGE_SIZE) break;
  }
  return rows;
}

async function fetchExistingCheckinStamps() {
  const stamps = new Map();
  const res = await sbFetch(
    '/rest/v1/inbound_sessions?session_key=like.checkin:*&select=session_key,updated_at,slots&limit=5000'
  );
  if (!res.ok || !Array.isArray(res.data)) return stamps;
  for (const row of res.data) {
    const key = String(row.session_key || '');
    if (!key.startsWith('checkin:')) continue;
    const tail10 = key.slice('checkin:'.length);
    const sentAt =
      Number(row.slots?.sentAt) || new Date(row.updated_at || 0).getTime() || 0;
    stamps.set(tail10, {
      sentAt,
      lastResult: String(row.slots?.lastResult || 'sent'),
    });
  }
  return stamps;
}

async function fetchWhatsAppUserSessions() {
  const sessions = [];
  const res = await sbFetch(
    '/rest/v1/inbound_sessions?channel=eq.whatsapp&session_key=like.wa:*&select=session_key,phone_e164,state,updated_at&limit=5000'
  );
  if (res.ok && Array.isArray(res.data)) {
    sessions.push(...res.data);
  }
  return sessions;
}

function getTimeMs(isoOrDate) {
  if (!isoOrDate) return 0;
  const ms = new Date(isoOrDate).getTime();
  return Number.isFinite(ms) ? ms : 0;
}

/**
 * Dispatches the default BloodNorms "Hi" menu every 5 days across registered donors
 * (and optionally past WhatsApp visitors who are not yet registered), respecting
 * DPDP `STOP` opt-outs and Meta 24h session windows.
 */
async function runPeriodicFiveDayCheckin({
  batchLimit = 45,
  forceInitial = false,
  includeNonDonors = true,
  dryRun = false,
} = {}) {
  const nowMs = Date.now();
  const safeBatchLimit = Math.min(200, Math.max(1, Number(batchLimit) || 45));
  const hasCheckinTemplate = Boolean((process.env.WHATSAPP_CHECKIN_TEMPLATE_NAME || '').trim());

  const [donorRows, checkinStamps, waSessions] = await Promise.all([
    fetchAllEligibleDonors(),
    fetchExistingCheckinStamps(),
    includeNonDonors ? fetchWhatsAppUserSessions() : Promise.resolve([]),
  ]);

  const seenPhones = new Set();
  const dueQueue = [];
  let optedOutSkipped = 0;

  for (const rawDonor of donorRows) {
    const awayReason = String(rawDonor.away_reason || '').toLowerCase();
    if (awayReason === 'whatsapp_stop') {
      optedOutSkipped += 1;
      continue;
    }

    const tail10 = last10(rawDonor.whatsapp_number || rawDonor.phone);
    if (!tail10 || tail10.length < 10 || seenPhones.has(tail10)) continue;
    seenPhones.add(tail10);

    const locRow = Array.isArray(rawDonor.donor_location)
      ? rawDonor.donor_location[0] || null
      : rawDonor.donor_location || null;
    const donor = { ...rawDonor, donor_location_row: locRow };

    const stamp = checkinStamps.get(tail10);
    const stampSentAt = stamp?.sentAt || 0;
    const donorActivityMs = Math.max(
      getTimeMs(donor.updated_at),
      getTimeMs(donor.created_at)
    );
    const lastInteractionMs = Math.max(stampSentAt, donorActivityMs);

    const retryableWindowClosed =
      hasCheckinTemplate && stamp?.lastResult === '131047';
    const isDue =
      retryableWindowClosed ||
      (forceInitial && !stamp) ||
      nowMs - lastInteractionMs >= CHECKIN_DUE_THRESHOLD_MS;

    if (isDue) {
      dueQueue.push({
        tail10,
        toDigits: toWhatsAppDigits(donor.whatsapp_number || donor.phone || tail10),
        payload: buildDonorCheckinPayload(donor),
        kind: 'donor',
      });
    }
  }

  if (includeNonDonors) {
    for (const s of waSessions) {
      const tail10 = last10(s.phone_e164 || s.session_key);
      if (!tail10 || tail10.length < 10 || seenPhones.has(tail10)) continue;
      if (String(s.state || '').toLowerCase() === 'opted_out') {
        optedOutSkipped += 1;
        seenPhones.add(tail10);
        continue;
      }
      seenPhones.add(tail10);

      const stamp = checkinStamps.get(tail10);
      const stampSentAt = stamp?.sentAt || 0;
      const lastInteractionMs = Math.max(stampSentAt, getTimeMs(s.updated_at));
      const isDue =
        (forceInitial && !stamp) ||
        nowMs - lastInteractionMs >= CHECKIN_DUE_THRESHOLD_MS;

      if (isDue) {
        dueQueue.push({
          tail10,
          toDigits: toWhatsAppDigits(s.phone_e164 || tail10),
          payload: buildNonDonorCheckinPayload(),
          kind: 'visitor',
        });
      }
    }
  }

  const slice = dueQueue.slice(0, safeBatchLimit);
  let sentCount = 0;
  let windowClosedCount = 0;
  let failedCount = 0;

  if (!dryRun) {
    for (let i = 0; i < slice.length; i += SEND_CHUNK_SIZE) {
      const chunk = slice.slice(i, i + SEND_CHUNK_SIZE);
      await Promise.all(
        chunk.map(async (item) => {
          if (!item.toDigits) {
            failedCount += 1;
            return;
          }
          const sendRes = await sendWhatsAppMessage(item.toDigits, item.payload);
          if (sendRes?.ok) {
            sentCount += 1;
            await recordFiveDayCheckinStamp(item.tail10, 'auto_5d', {
              lastResult: 'sent',
              kind: item.kind,
            });
          } else if (sendRes?.errorCode === 131047 || sendRes?.errorCode === 131026) {
            windowClosedCount += 1;
            // Record 131047 so Graph API is not hammered every single morning until template configured
            await recordFiveDayCheckinStamp(item.tail10, 'auto_5d', {
              lastResult: String(sendRes.errorCode),
              kind: item.kind,
            });
          } else {
            failedCount += 1;
          }
        })
      );
    }
  }

  return {
    ok: true,
    dryRun: Boolean(dryRun),
    totalScanned: seenPhones.size,
    optedOutSkipped,
    dueCount: dueQueue.length,
    processedCount: slice.length,
    sentCount,
    windowClosedCount,
    failedCount,
    remainingDueCount: Math.max(0, dueQueue.length - slice.length),
    templateConfigured: hasCheckinTemplate,
  };
}

module.exports = {
  FIVE_DAYS_MS,
  CHECKIN_DUE_THRESHOLD_MS,
  recordFiveDayCheckinStamp,
  buildDonorCheckinPayload,
  buildNonDonorCheckinPayload,
  runPeriodicFiveDayCheckin,
};
