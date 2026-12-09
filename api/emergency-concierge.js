// ============================================================================
// BloodNorms | api/emergency-concierge.js
// Pan-India Request Creation, Geocoding, Live Bank Lookup, & Intake Parsers
// ============================================================================

const { sbFetch, getSession, saveSession } = require('./_lib/supabase');
const { toE164 } = require('./_lib/phone');
const { resolveLocation, fetchNearestBanks } = require('./_lib/geo');
const { parseBloodGroup, extractJsonWithAI } = require('./_lib/ai-parser');
const {
  dispatchEmergency,
  expandSearchRadius,
  stopSearch,
  resumeSearch,
  updatePatientDetails,
} = require('./donor-dispatch');

/**
 * Formats verified DB blood banks or real OpenStreetMap blood banks nearby.
 * Returns honest fallback text when no blood banks exist near the requested place.
 */
async function formatLiveBanksReply({ lat, lng, locName, bloodGroup, isVoice = false }) {
  const banks = await fetchNearestBanks(lat, lng, bloodGroup, 3);
  if (isVoice) {
    if (banks.length === 0) {
      return `No listed blood banks were found immediately near ${locName}, so we are alerting verified volunteer ${bloodGroup} donors directly.`;
    }
    const top = banks[0];
    const stockNote = top.isPartnerVerified && Number(top.unitsAvailable) > 0
      ? `with ${top.unitsAvailable} units recorded`
      : 'please call directly to verify stock';
    return `Nearest blood centre is ${top.name}, ${top.distanceKm} kilometers away, ${stockNote}.`;
  }

  if (banks.length === 0) {
    return (
      `📍 *Area:* ${locName} | 🩸 *Group:* *${bloodGroup}*\n\n` +
      `No blood banks are currently listed within 25–50 km of *${locName}*.\n\n` +
      `Would you like us to **instantly call & message** registered volunteer donors nearby?`
    );
  }

  const allOsmDirectory = banks.every((b) => !b.isPartnerVerified);
  const bankLines = banks
    .map((b, i) => {
      const phoneStr = b.phones?.[0] ? `\n   📞 ${b.phones[0]}` : '';
      const badge = b.isPartnerVerified
        ? (b.unitsAvailable > 0 ? ` · *${b.unitsAvailable} units verified*` : ' · Partner Bank')
        : ' · Directory listing (call for stock)';
      return `${i + 1}. *${b.name}* (${b.distanceKm} km${badge})${phoneStr}`;
    })
    .join('\n\n');

  const header = allOsmDirectory
    ? `🏥 *Nearby Blood Banks (${bloodGroup}) near ${locName}:*\n*(Discovered via OpenStreetMap — call directly to confirm availability)*`
    : `🏥 *Nearest Verified Blood Centres (${bloodGroup}) near ${locName}:*`;

  const bankUrl =
    Number.isFinite(Number(lat)) && Number.isFinite(Number(lng))
      ? `https://bloodnorms.vercel.app/#/banks?lat=${encodeURIComponent(Number(lat).toFixed(5))}&lng=${encodeURIComponent(Number(lng).toFixed(5))}&place=${encodeURIComponent(locName || '')}&bg=${encodeURIComponent(bloodGroup || 'O+')}`
      : 'https://bloodnorms.vercel.app/#/banks';

  return (
    `${header}\n\n` +
    `${bankLines}\n\n` +
    `👉 *View Live Blood Banks & Map:*\n${bankUrl}\n\n` +
    `Would you like us to also **automatically call & WhatsApp** verified volunteer donors nearby?`
  );
}

/**
 * Creates a real blood emergency request in Supabase and fires WhatsApp + Voice dispatch.
 */
async function createBloodRequest({ phone, slots, details, origin = 'whatsapp' }) {
  const phoneE164 = toE164(phone) || '+910000000000';
  const loc = slots.location;
  if (!loc || !Number.isFinite(Number(loc.lat)) || !Number.isFinite(Number(loc.lng))) {
    throw new Error('Cannot create request without valid hospital coordinates.');
  }

  const body = {
    blood_group: slots.blood_group || 'O+',
    component: slots.component || 'whole_blood',
    units_needed: Math.min(10, Math.max(1, Number(details.units) || 1)),
    urgency: details.urgency || 'now',
    needed_by: new Date(Date.now() + 4 * 60 * 60 * 1000).toISOString(),
    hospital_name: details.hospital || loc.name || 'Hospital',
    hospital_lat: Number(loc.lat),
    hospital_lng: Number(loc.lng),
    hospital_area: loc.area || loc.city || loc.name || '',
    patient_first_name: details.name || 'Patient',
    patient_age: Math.min(110, Math.max(1, Number(details.age) || 35)),
    relation: 'family',
    reason: details.reason || 'Emergency medical need',
    requester_phone: phoneE164,
    requester_name: details.requesterName || details.name || 'Family Coordinator',
    allow_compatible: true,
    origin,
    status: 'searching',
    current_ring_km: 30.0,
  };

  const res = await sbFetch('/rest/v1/requests', {
    method: 'POST',
    headers: { Prefer: 'return=representation' },
    body,
  });

  const created = res.ok && Array.isArray(res.data) && res.data.length > 0 ? res.data[0] : null;
  if (!created) return { created: null, dispatch: null };

  const dispatch = await dispatchEmergency(created.id, { radiusKm: 30.0 });
  return { created, dispatch };
}

/**
 * Parses patient details cleanly with regex + optional AI structured extraction.
 */
async function parsePatientDetails(text) {
  const raw = String(text || '').trim();
  const unitsMatch = raw.match(/(\d+)\s*(?:unit|units|pkt|pkts|bag|bags|bottles?)/i);
  const ageMatch = raw.match(/(\d{1,2})\s*(?:yrs?|years?|y\/o|age)\b/i) || raw.match(/,\s*(\d{1,2})\s*(?:,|$)/);

  let units = unitsMatch ? parseInt(unitsMatch[1], 10) : 1;
  let age = ageMatch ? parseInt(ageMatch[1], 10) : 35;

  const parts = raw.split(/[,;\n]/).map((p) => p.replace(/[*_`"]/g, '').trim()).filter(Boolean);
  let name = parts[0]
    ? parts[0].replace(/\b(name|patient|mr|mrs|sri)\b[:\s]*/gi, '').replace(/[*_`"]/g, '').trim()
    : 'Patient';
  let reason = parts.length > 2 ? parts[2] : (/accident/i.test(raw) ? 'Accident surgery' : 'Emergency requirement');

  if (!unitsMatch || !ageMatch || parts.length < 2) {
    const ai = await extractJsonWithAI(
      'Extract patient details from this emergency blood message: {"name": string, "age": number, "units": number, "reason": string}. Use defaults name="Patient", age=35, units=1, reason="Emergency need" only if absent.',
      raw
    );
    if (ai) {
      if (ai.name) name = String(ai.name).trim();
      if (Number(ai.age) > 0) age = Number(ai.age);
      if (Number(ai.units) > 0) units = Number(ai.units);
      if (ai.reason) reason = String(ai.reason).trim();
    }
  }

  return {
    name: name || 'Patient',
    age: Math.min(110, Math.max(1, age)),
    units: Math.min(10, Math.max(1, units)),
    reason,
  };
}

/**
 * HTTP endpoint for Flutter Web/Mobile clients:
 * - GET/POST ?action=nearby_banks&lat=...&lng=...&bg=...&limit=10&radius_km=50
 * - GET/POST ?action=geocode&q=...
 */
async function handler(req, res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'DENY');
  res.setHeader('Cache-Control', 'no-store');

  if (req.method === 'OPTIONS') {
    return res.status(204).end();
  }

  const query = req.query || {};
  const body = req.body && typeof req.body === 'object' ? req.body : {};
  const action = String(query.action || body.action || 'nearby_banks').trim();

  try {
    if (action === 'geocode') {
      const q = String(query.q || body.q || '').trim().slice(0, 120);
      const latParam = query.lat ?? body.lat;
      const lngParam = query.lng ?? body.lng;
      const pinLat = Number(latParam);
      const pinLng = Number(lngParam);
      const hasValidPin =
        latParam !== undefined &&
        lngParam !== undefined &&
        Number.isFinite(pinLat) &&
        Number.isFinite(pinLng) &&
        pinLat >= -90 &&
        pinLat <= 90 &&
        pinLng >= -180 &&
        pinLng <= 180;
      const locPin = hasValidPin
        ? { latitude: pinLat, longitude: pinLng, address: q }
        : null;
      const loc = await resolveLocation(locPin, q);
      return res.status(200).json({ ok: Boolean(loc?.resolved), location: loc });
    }

    const lat = Number(query.lat ?? body.lat);
    const lng = Number(query.lng ?? body.lng);
    if (!Number.isFinite(lat) || !Number.isFinite(lng) || lat < -90 || lat > 90 || lng < -180 || lng > 180) {
      return res.status(400).json({ ok: false, error: 'Valid lat and lng are required' });
    }

    const bg = query.bg ?? body.bg ?? null;
    const limit = Math.min(Math.max(Number(query.limit ?? body.limit ?? 10) || 10, 1), 25);
    const radiusKm = Math.min(Math.max(Number(query.radius_km ?? body.radius_km ?? 50) || 50, 5), 100);

    const banks = await fetchNearestBanks(lat, lng, bg, limit, radiusKm);
    return res.status(200).json({ ok: true, count: banks.length, banks });
  } catch (err) {
    console.error('[emergency-concierge] HTTP error:', err);
    return res.status(500).json({ ok: false, error: 'Internal server error' });
  }
}

module.exports = Object.assign(handler, {
  extractBloodGroup: parseBloodGroup,
  resolveLocation,
  fetchNearestBanks,
  formatLiveBanksReply,
  getSession,
  saveSession,
  createBloodRequest,
  expandSearchRadius,
  updatePatientDetails,
  stopSearch,
  resumeSearch,
  parsePatientDetails,
});
