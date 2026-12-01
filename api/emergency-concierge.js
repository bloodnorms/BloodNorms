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

  return (
    `${header}\n\n` +
    `${bankLines}\n\n` +
    `👉 *View Live Blood Banks & Map:*\nhttps://bloodnorms.vercel.app/#/banks\n\n` +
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

  const parts = raw.split(/[,;\n]/).map((p) => p.trim()).filter(Boolean);
  let name = parts[0]
    ? parts[0].replace(/\b(name|patient|mr|mrs|sri)\b[:\s]*/gi, '').trim()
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

module.exports = {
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
};
