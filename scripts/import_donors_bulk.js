#!/usr/bin/env node
// ============================================================================
// BloodNorms | scripts/import_donors_bulk.js
// Privacy-Safe Bulk Donor Validator & Idempotent Upsert CLI
//
// Features:
//   - Defaults to --dry-run (reads & validates rows, prints zero PII)
//   - Supports .csv and .xlsx (reads .xlsx via local Python openpyxl JSON dump)
//   - Normalizes Indian phone numbers (E.164 + trailing-10-digit deduplication,
//     safely strips Excel float ".0" suffixes)
//   - Normalizes Blood Group aliases ("O +ve", "o pos", "AB negative" -> "O+", "AB-")
//   - Caches Nominatim geocoding per unique location query to avoid rate-limit bans
//   - With --apply, reads SUPABASE_URL & SUPABASE_SERVICE_ROLE_KEY from .env/env
//     and idempotently upserts public.donors + public.donor_location
//
// Usage:
//   node scripts/import_donors_bulk.js --file data_of_ggu/students.xlsx --dry-run
//   node scripts/import_donors_bulk.js --file data_of_ggu/students.xlsx --default-location "Rajahmundry, Andhra Pradesh" --apply
// ============================================================================

'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { toE164, toWhatsAppDigits, last10 } = require('../api/_lib/phone');
const { parseBloodGroup } = require('../api/_lib/ai-parser');
const { resolveLocation } = require('../api/_lib/geo');
const { sbFetch } = require('../api/_lib/supabase');

function parseCliArgs(argv) {
  const args = { dryRun: true, file: '', defaultLocation: '', defaultRadiusKm: 25 };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--apply') args.dryRun = false;
    else if (a === '--dry-run') args.dryRun = true;
    else if (a === '--file' && argv[i + 1]) args.file = argv[++i];
    else if (a.startsWith('--file=')) args.file = a.slice('--file='.length);
    else if (a === '--default-location' && argv[i + 1]) args.defaultLocation = argv[++i];
    else if (a.startsWith('--default-location=')) args.defaultLocation = a.slice('--default-location='.length);
    else if (a === '--radius-km' && argv[i + 1]) args.defaultRadiusKm = Number(argv[++i]) || 25;
    else if (a.startsWith('--radius-km=')) args.defaultRadiusKm = Number(a.slice('--radius-km='.length)) || 25;
  }
  return args;
}

function loadEnvIfNeeded() {
  if (process.env.SUPABASE_SERVICE_ROLE_KEY) return;
  const envPath = path.resolve(process.cwd(), '.env');
  if (!fs.existsSync(envPath)) return;
  for (const line of fs.readFileSync(envPath, 'utf8').split(/\r?\n/)) {
    const m = line.match(/^([A-Za-z_][A-Za-z0-9_]*)=(.*)$/);
    if (m && !process.env[m[1]]) {
      process.env[m[1]] = m[2].replace(/^['"]|['"]$/g, '');
    }
  }
}

function parseCsvRows(csvText) {
  const lines = [];
  let curRow = [];
  let curCell = '';
  let inQuotes = false;
  for (let i = 0; i < csvText.length; i++) {
    const ch = csvText[i];
    const nxt = csvText[i + 1];
    if (inQuotes) {
      if (ch === '"' && nxt === '"') {
        curCell += '"';
        i++;
      } else if (ch === '"') {
        inQuotes = false;
      } else {
        curCell += ch;
      }
    } else if (ch === '"') {
      inQuotes = true;
    } else if (ch === ',') {
      curRow.push(curCell);
      curCell = '';
    } else if (ch === '\r' && nxt === '\n') {
      curRow.push(curCell);
      lines.push(curRow);
      curRow = [];
      curCell = '';
      i++;
    } else if (ch === '\n') {
      curRow.push(curCell);
      lines.push(curRow);
      curRow = [];
      curCell = '';
    } else {
      curCell += ch;
    }
  }
  if (curCell.length > 0 || curRow.length > 0) {
    curRow.push(curCell);
    lines.push(curRow);
  }
  if (lines.length === 0) return [];
  const headers = lines[0].map((h) => String(h || '').trim());
  return lines.slice(1).map((vals) => {
    const row = {};
    headers.forEach((h, idx) => {
      if (h) row[h] = vals[idx] ?? '';
    });
    return row;
  });
}

function loadSpreadsheetRows(filePath) {
  const ext = path.extname(filePath).toLowerCase();
  if (ext === '.csv') {
    return parseCsvRows(fs.readFileSync(filePath, 'utf8'));
  }
  if (ext === '.xlsx' || ext === '.xlsm') {
    const pyScript = [
      'import json, sys, openpyxl',
      'wb = openpyxl.load_workbook(sys.argv[1], read_only=True, data_only=True)',
      'ws = wb.active',
      'it = iter(ws.iter_rows(values_only=True))',
      'headers = [str(h or "").strip() for h in next(it)]',
      'out = []',
      'for r in it:',
      '    if not any(v is not None and str(v).strip() != "" for v in r): continue',
      '    out.append({headers[i]: ("" if i >= len(r) or r[i] is None else str(r[i]).strip()) for i in range(len(headers)) if headers[i]})',
      'print(json.dumps(out, ensure_ascii=False))',
    ].join('\n');
    const jsonOut = execFileSync('python', ['-c', pyScript, filePath], {
      encoding: 'utf8',
      maxBuffer: 50 * 1024 * 1024,
    });
    return JSON.parse(jsonOut);
  }
  throw new Error(`Unsupported file extension "${ext}". Use .csv or .xlsx.`);
}

function pickField(row, patterns) {
  for (const key of Object.keys(row)) {
    const kNorm = key.toLowerCase().replace(/[^a-z0-9]/g, '');
    if (patterns.some((p) => p.test(kNorm))) {
      const val = String(row[key] ?? '').trim();
      if (val && val.toLowerCase() !== 'none' && val.toLowerCase() !== 'null') return val;
    }
  }
  return '';
}

function normalizePhoneField(raw) {
  if (!raw) return null;
  let cleaned = String(raw).trim();
  // Strip Excel float suffix like "9876543210.0"
  cleaned = cleaned.replace(/\.0+$/, '');
  const match = cleaned.match(/(?:^|\D)(?:\+?91[\s.-]*)?0?([6-9](?:[\s.-]*\d){9})(?!\d)/);
  if (!match) return null;
  const t10 = match[1].replace(/\D/g, '');
  if (!/^[6-9]\d{9}$/.test(t10)) return null;
  return {
    tail10: t10,
    e164: toE164(t10),
    waDigits: toWhatsAppDigits(t10),
  };
}

function normalizeGenderField(raw) {
  const s = String(raw || '').trim().toLowerCase();
  if (!s) return 'male';
  if (/^(f|female|woman|girl)/.test(s)) return 'female';
  if (/^(m|male|man|boy)/.test(s)) return 'male';
  return 'other';
}

function normalizeBloodGroupField(raw) {
  if (!raw) return null;
  const cleaned = String(raw)
    .replace(/\bve\b/gi, '')
    .replace(/\s*\+\s*/g, '+')
    .replace(/\s*-\s*/g, '-')
    .trim();
  return parseBloodGroup(cleaned, false);
}

async function run() {
  const args = parseCliArgs(process.argv.slice(2));
  if (!args.file) {
    console.error('Usage: node scripts/import_donors_bulk.js --file <path.xlsx|.csv> [--default-location "City, State"] [--dry-run|--apply]');
    process.exit(1);
  }
  const absPath = path.resolve(process.cwd(), args.file);
  if (!fs.existsSync(absPath)) {
    console.error(`File not found: ${absPath}`);
    process.exit(1);
  }

  if (!args.dryRun) {
    loadEnvIfNeeded();
    if (!process.env.SUPABASE_SERVICE_ROLE_KEY) {
      console.error('Missing SUPABASE_SERVICE_ROLE_KEY in environment or .env for --apply mode.');
      process.exit(1);
    }
  }

  const rawRows = loadSpreadsheetRows(absPath);
  const geoCache = new Map();
  const seenPhones = new Set();

  const stats = {
    mode: args.dryRun ? 'dry-run' : 'apply',
    totalRows: rawRows.length,
    readyRows: 0,
    skippedInvalidPhone: 0,
    skippedDuplicatePhone: 0,
    skippedInvalidBloodGroup: 0,
    skippedMissingLocation: 0,
    uniqueLocationQueries: 0,
    upsertedDonors: 0,
    failedUpserts: 0,
  };

  let lastGeoNetAt = 0;
  async function resolveCachedLocation(queryText) {
    const key = String(queryText || '').trim().toLowerCase();
    if (!key) return null;
    if (geoCache.has(key)) return geoCache.get(key);
    // Respect public Nominatim 1 req/sec rate limit for uncached queries
    const waitMs = Math.max(0, 1100 - (Date.now() - lastGeoNetAt));
    if (waitMs > 0 && lastGeoNetAt > 0) {
      await new Promise((r) => setTimeout(r, waitMs));
    }
    stats.uniqueLocationQueries++;
    lastGeoNetAt = Date.now();
    const resolved = await resolveLocation(null, queryText);
    const val = resolved?.resolved && Number.isFinite(Number(resolved.lat)) ? resolved : null;
    geoCache.set(key, val);
    return val;
  }

  const prepared = [];
  for (const row of rawRows) {
    const rawPhone = pickField(row, [/^whatsapp/, /mobile/, /phone/, /contact/, /^cell$/]);
    const phoneNorm = normalizePhoneField(rawPhone);
    if (!phoneNorm) {
      stats.skippedInvalidPhone++;
      continue;
    }
    if (seenPhones.has(phoneNorm.tail10)) {
      stats.skippedDuplicatePhone++;
      continue;
    }
    seenPhones.add(phoneNorm.tail10);

    const rawBg = pickField(row, [/blood/, /^bg$/, /^group$/]);
    const bg = normalizeBloodGroupField(rawBg);
    if (!bg) {
      stats.skippedInvalidBloodGroup++;
      continue;
    }

    const fullName = pickField(row, [/fullname/, /^name$/, /studentname/, /donorname/]) || 'Volunteer Donor';
    const firstName = fullName.split(/\s+/)[0] || 'Donor';
    const email = pickField(row, [/email/, /mail/]) || null;
    const gender = normalizeGenderField(pickField(row, [/gender/, /sex/]));
    const rawAge = Number(pickField(row, [/^age$/]));
    const age = Number.isFinite(rawAge) && rawAge >= 18 && rawAge <= 65 ? Math.round(rawAge) : 21;
    const dob = `${new Date().getFullYear() - age}-01-15`;
    const areaVal = pickField(row, [/^area$/, /locality/, /hostel/, /village/, /mandal/]);
    const cityVal = pickField(row, [/^city$/, /district/, /town/, /address/, /location/]);
    const pinVal = pickField(row, [/pin/, /postal/, /zip/]);
    const locQuery = [areaVal, cityVal, pinVal].filter(Boolean).join(', ') || args.defaultLocation;

    const loc = await resolveCachedLocation(locQuery);
    if (!loc) {
      stats.skippedMissingLocation++;
      continue;
    }

    stats.readyRows++;
    prepared.push({
      phoneNorm,
      donorPayload: {
        full_name: fullName,
        first_name: firstName,
        phone: phoneNorm.e164,
        whatsapp_number: phoneNorm.waDigits,
        email,
        dob,
        gender,
        blood_group: bg,
        platelets_ok: false,
        health_clear: true,
        consents_accepted: true,
        consents_json: { bulk_import: true, imported_at: new Date().toISOString() },
        city: loc.city || loc.name,
        area: areaVal || loc.area || loc.city,
        travel_radius_km: args.defaultRadiusKm,
        max_travel_km: args.defaultRadiusKm,
        is_away: false,
        state: 'active',
        trust_level: 1,
        registered_via: 'bulk_import',
        updated_at: new Date().toISOString(),
      },
      loc,
    });
  }

  if (!args.dryRun) {
    for (const item of prepared) {
      const existing = await sbFetch(
        `/rest/v1/donors?or=(phone.ilike.*${item.phoneNorm.tail10}*,whatsapp_number.ilike.*${item.phoneNorm.tail10}*)&select=id&limit=1`
      );
      let donorId = existing.ok && existing.data?.[0]?.id ? existing.data[0].id : null;
      if (donorId) {
        const up = await sbFetch(`/rest/v1/donors?id=eq.${encodeURIComponent(donorId)}`, {
          method: 'PATCH',
          headers: { Prefer: 'return=minimal' },
          body: item.donorPayload,
        });
        if (!up.ok) {
          stats.failedUpserts++;
          continue;
        }
      } else {
        const ins = await sbFetch('/rest/v1/donors', {
          method: 'POST',
          headers: { Prefer: 'return=representation' },
          body: item.donorPayload,
        });
        if (!ins.ok || !ins.data?.[0]?.id) {
          stats.failedUpserts++;
          continue;
        }
        donorId = ins.data[0].id;
      }

      const locRes = await sbFetch('/rest/v1/donor_location?on_conflict=donor_id', {
        method: 'POST',
        headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
        body: {
          donor_id: donorId,
          home_lat: Number(item.loc.lat),
          home_lng: Number(item.loc.lng),
          area: item.donorPayload.area,
          city: item.donorPayload.city,
          max_travel_km: args.defaultRadiusKm,
        },
      });
      if (!locRes.ok) {
        stats.failedUpserts++;
        continue;
      }
      stats.upsertedDonors++;
    }
  }

  console.log(JSON.stringify(stats, null, 2));
}

if (require.main === module) {
  run().catch((err) => {
    console.error('[import_donors_bulk] Fatal error:', err?.message || err);
    process.exit(1);
  });
}

module.exports = {
  parseCsvRows,
  normalizePhoneField,
  normalizeBloodGroupField,
  normalizeGenderField,
};
