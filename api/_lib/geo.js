// ============================================================================
// BloodNorms | api/_lib/geo.js
// Pan-India Live OpenStreetMap Nominatim + Overpass + PostGIS Blood Bank Discovery
// Zero hardcoded pilot city fallbacks or fake location snapping
// ============================================================================

const { sbRpc } = require('./supabase');

const NOMINATIM_BASE =
  (process.env.OSM_NOMINATIM_URL || '').trim().replace(/\/+$/, '') ||
  'https://nominatim.openstreetmap.org';

const OVERPASS_URL = 'https://overpass-api.de/api/interpreter';

function haversineKm(lat1, lng1, lat2, lng2) {
  const toRad = (d) => (d * Math.PI) / 180;
  const r = 6371;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) ** 2;
  return r * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

async function queryNominatim(query, isPincode = false) {
  const qs = isPincode
    ? `postalcode=${encodeURIComponent(query)}&country=India&format=json&addressdetails=1&limit=1`
    : `q=${encodeURIComponent(query)}&countrycodes=in&format=json&addressdetails=1&limit=1`;
  try {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 5000);
    const res = await fetch(`${NOMINATIM_BASE}/search?${qs}`, {
      headers: {
        'User-Agent': 'BloodNorms-Emergency-Locator/1.0 (ops@bloodnorms.org)',
        Accept: 'application/json',
      },
      signal: controller.signal,
    });
    clearTimeout(timer);
    if (!res.ok) return null;
    const rows = await res.json();
    if (Array.isArray(rows) && rows.length > 0) {
      const hit = rows[0];
      const lat = Number(hit.lat);
      const lng = Number(hit.lon);
      if (Number.isFinite(lat) && Number.isFinite(lng)) {
        const addr = hit.address || {};
        const area =
          addr.neighbourhood ||
          addr.suburb ||
          addr.hospital ||
          addr.residential ||
          addr.road ||
          addr.village ||
          '';
        const city =
          addr.city ||
          addr.town ||
          addr.state_district ||
          addr.district ||
          addr.state ||
          '';
        const shortLabel =
          [area, city].filter(Boolean).join(', ') ||
          hit.display_name?.split(',').slice(0, 3).join(', ').trim() ||
          query;
        return {
          resolved: true,
          name: shortLabel,
          lat,
          lng,
          city: city || area || query,
          area: area || city || query,
        };
      }
    }
  } catch (_) {}
  return null;
}

async function reverseGeocode(lat, lng) {
  try {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 4500);
    const res = await fetch(
      `${NOMINATIM_BASE}/reverse?lat=${lat}&lon=${lng}&format=json&addressdetails=1`,
      {
        headers: {
          'User-Agent': 'BloodNorms-Emergency-Locator/1.0 (ops@bloodnorms.org)',
          Accept: 'application/json',
        },
        signal: controller.signal,
      }
    );
    clearTimeout(timer);
    if (!res.ok) return null;
    const data = await res.json();
    const addr = data?.address;
    if (!addr) return null;
    const area =
      addr.neighbourhood ||
      addr.suburb ||
      addr.residential ||
      addr.village ||
      addr.road ||
      '';
    const city =
      addr.city ||
      addr.town ||
      addr.district ||
      addr.state_district ||
      addr.state ||
      '';
    return {
      name:
        [area, city].filter(Boolean).join(', ') ||
        data.display_name ||
        `GPS (${lat.toFixed(4)}, ${lng.toFixed(4)})`,
      area: area || city,
      city: city || area,
    };
  } catch (_) {
    return null;
  }
}

/**
 * Resolves GPS pin, 6-digit Indian pincode, or free-text place anywhere in India.
 * Returns { resolved: false } honestly instead of snapping unknown places to another city.
 */
async function resolveLocation(locationObj, fallbackText = '') {
  const lat = locationObj?.latitude ? Number(locationObj.latitude) : null;
  const lng = locationObj?.longitude ? Number(locationObj.longitude) : null;
  let rawName = (locationObj?.name || locationObj?.address || '').trim();

  if (Number.isFinite(lat) && Number.isFinite(lng) && lat !== 0 && lng !== 0) {
    let area = rawName || '';
    let city = '';
    if (!rawName || rawName === 'Your Location' || !city) {
      const rev = await reverseGeocode(lat, lng);
      if (rev) {
        if (!rawName || rawName === 'Your Location') {
          rawName = rev.name;
        }
        area = area && area !== 'Your Location' ? area : rev.area;
        city = rev.city;
      } else if (!rawName) {
        rawName = `GPS (${lat.toFixed(4)}, ${lng.toFixed(4)})`;
      }
    }
    return {
      resolved: true,
      name: rawName,
      lat,
      lng,
      area: area || rawName,
      city: city || area || 'India',
    };
  }

  const cleanText = String(
    fallbackText ||
      (typeof locationObj === 'string'
        ? locationObj
        : locationObj?.name || locationObj?.address || '') ||
      ''
  )
    .replace(/\b(location|area|place|near|at|pincode)\b/gi, ' ')
    .replace(/\s+/g, ' ')
    .trim();

  // 1. 6-digit Indian pincode
  const pinMatch = cleanText.match(/\b([1-9][0-9]{5})\b/);
  if (pinMatch) {
    const pin = pinMatch[1];
    const rpc = await sbRpc('pincode_lookup', { p_code: pin });
    if (rpc.ok && Array.isArray(rpc.data) && rpc.data.length > 0) {
      const p = rpc.data[0];
      return {
        resolved: true,
        name: `${p.office_name}, ${p.district} (${pin})`,
        lat: Number(p.lat),
        lng: Number(p.lng),
        city: p.district,
        area: p.office_name,
      };
    }
    const pinGeo = await queryNominatim(pin, true);
    if (pinGeo) return pinGeo;
  }

  // 2. Live OpenStreetMap Nominatim search across all of India
  if (cleanText.length >= 2) {
    const nom = await queryNominatim(cleanText, false);
    if (nom) return nom;
  }

  return {
    resolved: false,
    name: cleanText,
    lat: null,
    lng: null,
    city: '',
    area: cleanText,
  };
}

/**
 * Live Pan-India OpenStreetMap Overpass query for real blood banks near any coordinate.
 */
async function queryExternalBloodBanks(lat, lng, radiusMeters = 25000, limit = 10) {
  const query = `[out:json][timeout:8];(nwr["amenity"="blood_bank"](around:${radiusMeters},${lat},${lng});nwr["healthcare"="blood_bank"](around:${radiusMeters},${lat},${lng});nwr["healthcare:speciality"~"blood",i](around:${radiusMeters},${lat},${lng}););out center ${limit * 3};`;
  const overpassEndpoints = [
    OVERPASS_URL,
    'https://overpass.kumi.systems/api/interpreter',
  ];

  for (const endpoint of overpassEndpoints) {
    try {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 5500);
      const res = await fetch(endpoint, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          Accept: 'application/json',
          'User-Agent': 'BloodNorms-Emergency-Locator/1.0 (ops@bloodnorms.org)',
        },
        body: `data=${encodeURIComponent(query)}`,
        signal: controller.signal,
      });
      clearTimeout(timer);
      if (res.ok) {
        const data = await res.json();
        const elements = Array.isArray(data?.elements) ? data.elements : [];
        const seen = new Set();
        const mapped = elements
          .map((el) => {
            const bLat = Number(el.lat ?? el.center?.lat);
            const bLng = Number(el.lon ?? el.center?.lon);
            const tags = el.tags || {};
            const name = tags.name || tags['name:en'];
            if (!name || !Number.isFinite(bLat) || !Number.isFinite(bLng)) return null;
            const dedupeKey = name.toLowerCase().replace(/\s+/g, ' ').trim();
            if (seen.has(dedupeKey)) return null;
            seen.add(dedupeKey);
            const dist = haversineKm(lat, lng, bLat, bLng);
            const phone = tags.phone || tags['contact:phone'] || tags['contact:mobile'] || '';
            const phones = String(phone)
              .split(/[;,]/)
              .map((p) => p.replace(/\.+$/, '').trim())
              .filter(Boolean);
            const addrParts = [
              tags['addr:street'],
              tags['addr:suburb'] || tags['addr:neighbourhood'],
              tags['addr:city'] || tags['addr:district'],
            ].filter(Boolean);
            return {
              id: `osm-${el.id}`,
              name,
              address: addrParts.join(', ') || tags['addr:full'] || '',
              city: tags['addr:city'] || tags['addr:district'] || '',
              phones,
              lat: bLat,
              lng: bLng,
              distanceKm: dist.toFixed(1),
              distanceNum: dist,
              unitsAvailable: null,
              is24x7: /24\/?7/i.test(tags.opening_hours || ''),
              isPartnerVerified: false,
            };
          })
          .filter(Boolean)
          .sort((a, b) => a.distanceNum - b.distanceNum)
          .slice(0, limit);

        if (mapped.length > 0) return mapped;
      }
    } catch (_) {}
  }

  // Nominatim bounding-box search for "blood bank" as fallback
  try {
    const delta = Math.max(0.25, radiusMeters / 111000);
    const viewbox = `${lng - delta},${lat + delta},${lng + delta},${lat - delta}`;
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 5000);
    const res = await fetch(
      `${NOMINATIM_BASE}/search?q=blood+bank&countrycodes=in&viewbox=${encodeURIComponent(viewbox)}&bounded=1&format=json&addressdetails=1&extratags=1&limit=${limit}`,
      {
        headers: {
          'User-Agent': 'BloodNorms-Emergency-Locator/1.0 (ops@bloodnorms.org)',
          Accept: 'application/json',
        },
        signal: controller.signal,
      }
    );
    clearTimeout(timer);
    if (res.ok) {
      const rows = await res.json();
      if (Array.isArray(rows)) {
        return rows
          .map((item) => {
            const bLat = Number(item.lat);
            const bLng = Number(item.lon);
            if (!Number.isFinite(bLat) || !Number.isFinite(bLng)) return null;
            const dist = haversineKm(lat, lng, bLat, bLng);
            const addr = item.address || {};
            const extra = item.extratags || {};
            const phone = extra.phone || extra['contact:phone'] || extra['contact:mobile'] || '';
            const phones = String(phone)
              .split(/[;,]/)
              .map((p) => p.replace(/\.+$/, '').trim())
              .filter(Boolean);
            return {
              id: `nom-${item.place_id}`,
              name: item.name || item.display_name?.split(',')[0] || 'Blood Bank',
              address: item.display_name || '',
              city: addr.city || addr.town || addr.state_district || '',
              phones,
              lat: bLat,
              lng: bLng,
              distanceKm: dist.toFixed(1),
              distanceNum: dist,
              unitsAvailable: null,
              is24x7: /24\/?7/i.test(extra.opening_hours || ''),
              isPartnerVerified: false,
            };
          })
          .filter(Boolean)
          .sort((a, b) => a.distanceNum - b.distanceNum)
          .slice(0, limit);
      }
    }
  } catch (_) {}

  return [];
}

/**
 * Queries partner blood banks within 50km in Supabase first;
 * if none registered in that city, discovers real OpenStreetMap blood banks nearby.
 */
async function fetchNearestBanks(lat, lng, bloodGroup = null, limit = 3, radiusKm = 50) {
  const numLat = Number(lat);
  const numLng = Number(lng);
  if (!Number.isFinite(numLat) || !Number.isFinite(numLng)) {
    return [];
  }

  const rpc = await sbRpc('nearest_banks', {
    p_lat: numLat,
    p_lng: numLng,
    p_group: bloodGroup || null,
    p_component: 'whole_blood',
    p_limit: limit,
    p_max_km: Number(radiusKm) || 50.0,
  });

  if (rpc.ok && Array.isArray(rpc.data) && rpc.data.length > 0) {
    return rpc.data
      .map((b) => {
        const bLat = Number(b.lat ?? b.latitude);
        const bLng = Number(b.lng ?? b.longitude);
        const computedDist =
          Number.isFinite(bLat) && Number.isFinite(bLng)
            ? haversineKm(numLat, numLng, bLat, bLng)
            : Number(b.distance_km ?? 0);
        return {
          id: b.bank_id || b.id,
          name: b.bank_name || b.name,
          address: b.address || '',
          city: b.city || '',
          phones: Array.isArray(b.phones) ? b.phones : [],
          lat: Number.isFinite(bLat) ? bLat : null,
          lng: Number.isFinite(bLng) ? bLng : null,
          distanceKm: computedDist.toFixed(1),
          distanceNum: computedDist,
          unitsAvailable: Number(b.units_available ?? b.stock_units ?? 0),
          is24x7: Boolean(b.is_24x7),
          isPartnerVerified: true,
        };
      })
      .filter((b) => b.distanceNum <= (Number(radiusKm) || 50.0));
  }

  const radiusMeters = Math.min(Math.round((Number(radiusKm) || 35) * 1000), 60000);
  return queryExternalBloodBanks(numLat, numLng, radiusMeters, limit);
}

module.exports = {
  resolveLocation,
  reverseGeocode,
  fetchNearestBanks,
  haversineKm,
};
