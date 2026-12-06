// ============================================================================
// BloodNorms | scripts/send_cold_outreach.js
// Isolated Cold-Outreach CLI Sender (Single Test Number or CSV Batch)
// CSV Columns Supported: Mobile Number, Full Name, Date of Birth (DD-MM-YYYY), Gender, Blood Group
// Usage:
//   node scripts/send_cold_outreach.js --csv sample.csv [--dry-run] [--force-resend]
//   node scripts/send_cold_outreach.js --phone 9849497911 [--name "..." --dob "12-06-2007" --gender "Male" --bg "O+"]
// ============================================================================

'use strict';

const fs = require('fs');
const path = require('path');

// Load .env strictly in-memory without ever logging secret values
function loadLocalEnv() {
  const envPath = path.resolve(__dirname, '..', '.env');
  if (!fs.existsSync(envPath)) return;
  for (const line of fs.readFileSync(envPath, 'utf8').split(/\r?\n/)) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith('#')) continue;
    const eqIdx = trimmed.indexOf('=');
    if (eqIdx <= 0) continue;
    const key = trimmed.slice(0, eqIdx).trim();
    const val = trimmed.slice(eqIdx + 1).trim().replace(/^['"]|['"]$/g, '');
    if (key && !process.env[key]) {
      process.env[key] = val;
    }
  }
}

loadLocalEnv();

const { sbFetch, getSession, saveSession } = require('../api/_lib/supabase');
const { last10, toE164, toWhatsAppDigits } = require('../api/_lib/phone');
const { parseBloodGroup, parseGender } = require('../api/_lib/ai-parser');
const { BLOOD_GROUPS, findDonorByPhone } = require('../api/_lib/donor-registration');
const { sendWhatsAppMessage, uploadMediaFileToMeta } = require('../api/whatsapp-sender');
const {
  parseDobFlexible,
  computeAgeFromDob,
  buildColdOutreachInteractivePayload,
  saveColdProfileSnapshot,
} = require('../api/_lib/cold-outreach');

function parseArgs(argv) {
  const args = {
    phone: '',
    name: '',
    dob: '',
    gender: '',
    bg: '',
    age: '',
    csv: '',
    media: path.resolve(__dirname, '..', 'public', 'assets', 'bloodnorms_agent_guide.jpg'),
    template: (process.env.WHATSAPP_COLD_OUTREACH_TEMPLATE_NAME || '').trim(),
    templateLang: (process.env.WHATSAPP_COLD_OUTREACH_TEMPLATE_LANG || 'en_US').trim(),
    limit: 250,
    delayMs: 120,
    dryRun: false,
    forceResend: false,
  };
  for (let i = 0; i < argv.length; i += 1) {
    const k = argv[i];
    const v = argv[i + 1];
    if (k === '--phone' && v) { args.phone = v; i += 1; }
    else if (k === '--name' && v) { args.name = v; i += 1; }
    else if (k === '--dob' && v) { args.dob = v; i += 1; }
    else if (k === '--gender' && v) { args.gender = v; i += 1; }
    else if (k === '--bg' && v) { args.bg = v; i += 1; }
    else if (k === '--age' && v) { args.age = v; i += 1; }
    else if (k === '--csv' && v) { args.csv = v; i += 1; }
    else if (k === '--media' && v) { args.media = path.resolve(v); i += 1; }
    else if (k === '--template' && v) { args.template = v; i += 1; }
    else if (k === '--template-lang' && v) { args.templateLang = v; i += 1; }
    else if (k === '--limit' && v) { args.limit = Math.max(1, Number(v) || 250); i += 1; }
    else if (k === '--delay-ms' && v) { args.delayMs = Math.max(20, Number(v) || 120); i += 1; }
    else if (k === '--dry-run') { args.dryRun = true; }
    else if (k === '--force-resend') { args.forceResend = true; }
  }
  return args;
}

function parseCsvLine(line) {
  const out = [];
  let cur = '';
  let inQuotes = false;
  for (let i = 0; i < line.length; i += 1) {
    const ch = line[i];
    if (ch === '"') {
      inQuotes = !inQuotes;
    } else if (ch === ',' && !inQuotes) {
      out.push(cur.trim());
      cur = '';
    } else {
      cur += ch;
    }
  }
  out.push(cur.trim());
  return out;
}

function readTargetsFromCsv(csvPath) {
  const raw = fs.readFileSync(path.resolve(csvPath), 'utf8').trim();
  if (!raw) return [];
  const lines = raw.split(/\r?\n/).filter(Boolean);
  const headers = parseCsvLine(lines[0]).map((h) => h.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_|_$/g, ''));
  const targets = [];

  for (let i = 1; i < lines.length; i += 1) {
    const vals = parseCsvLine(lines[i]);
    const row = {};
    headers.forEach((h, idx) => {
      row[h] = (vals[idx] || '').trim();
    });
    const phone =
      row.mobile_number ||
      row.phone ||
      row.mobile ||
      row.whatsapp ||
      row.whatsapp_number ||
      row.number ||
      '';
    const tail = last10(phone);
    if (!tail || !/^[6-9]\d{9}$/.test(tail)) continue;

    const fullName = row.full_name || row.name || row.donor_name || '';
    const rawDob = row.date_of_birth || row.dob || row.birth_date || '';
    const rawGender = row.gender || row.sex || '';
    const rawBg = row.blood_group || row.bg || row.group || '';
    const rawAge = row.age || '';

    targets.push({
      phone: toE164(tail),
      tail10: tail,
      name: fullName,
      dob: rawDob,
      gender: rawGender,
      bloodGroup: rawBg,
      age: rawAge,
    });
  }
  return targets;
}

function dobFromAge(ageNum) {
  const valid = Number(ageNum) >= 18 && Number(ageNum) <= 65 ? Math.round(Number(ageNum)) : 25;
  return `${new Date().getFullYear() - valid}-01-15`;
}

/**
 * Normalizes a CSV/CLI cold-outreach entry into structured profile + missing flags.
 */
function buildColdTargetProfile(target) {
  const parsedDob = parseDobFlexible(target.dob);
  const computedAge = parsedDob ? computeAgeFromDob(parsedDob.iso) : null;
  const ageNum = computedAge !== null
    ? computedAge
    : (Number(String(target.age || '').replace(/[^\d]/g, '')) || null);
  const parsedBg = parseBloodGroup(target.bloodGroup || '', false);
  const validBg = parsedBg && BLOOD_GROUPS.includes(parsedBg) ? parsedBg : '';
  const parsedGender = parseGender(target.gender || '');

  const fullName = String(target.name || '').replace(/\s+/g, ' ').trim();

  return {
    name: fullName || 'Not provided',
    nameMissing: !fullName,
    phone: target.phone,
    dobIso: parsedDob ? parsedDob.iso : (ageNum ? dobFromAge(ageNum) : null),
    dobDisplay: parsedDob ? parsedDob.display : null,
    age: ageNum,
    dobMissing: !parsedDob && !ageNum,
    gender: parsedGender || '',
    genderMissing: !parsedGender,
    bloodGroup: validBg,
    bloodGroupMissing: !validBg,
  };
}

/**
 * Treats EVERY uploaded cold-outreach contact (even if their phone was already in `public.donors`)
 * as a fresh cold-outreach entry:
 *   - Uploads CSV fields cleanly to `public.donors`
 *   - Forces `state: 'pending'` so live emergencies NEVER call until they confirm
 *   - Clears stale `city`/`area` and `donor_location` until they verify location on WhatsApp
 */
async function upsertFreshColdDonorRecord(profile, existingDonor) {
  const nowIso = new Date().toISOString();
  const fullName = profile.nameMissing ? (existingDonor?.full_name || 'BloodNorms Contact') : profile.name;
  const firstName = fullName.split(/\s+/)[0] || fullName;

  // Placeholder values strictly while `state: 'pending'` (if DOB or Blood Group was blank in CSV)
  const dbDob = profile.dobIso || '1999-01-01';
  const dbBg = profile.bloodGroup || 'O+';
  const dbGender = profile.gender || 'male';

  const payload = {
    full_name: fullName,
    first_name: firstName,
    phone: profile.phone,
    whatsapp_number: toWhatsAppDigits(profile.phone),
    dob: dbDob,
    gender: dbGender,
    weight_kg: Number(existingDonor?.weight_kg) || 60,
    blood_group: dbBg,
    platelets_ok: false,
    health_clear: true,
    consents_accepted: true,
    city: '',
    area: '',
    travel_radius_km: Number(existingDonor?.travel_radius_km) || 10,
    max_travel_km: Number(existingDonor?.max_travel_km) || 10,
    state: 'pending',
    is_away: false,
    away_reason: null,
    registered_via: 'whatsapp_cold_pending',
    updated_at: nowIso,
  };

  let savedRow = null;
  if (existingDonor?.id) {
    const patchRes = await sbFetch(`/rest/v1/donors?id=eq.${encodeURIComponent(existingDonor.id)}&select=*`, {
      method: 'PATCH',
      headers: { Prefer: 'return=representation' },
      body: payload,
    });
    savedRow = patchRes.ok && Array.isArray(patchRes.data) ? patchRes.data[0] || existingDonor : existingDonor;
    // Clear stale donor_location until user re-confirms location in this cold outreach
    await sbFetch(`/rest/v1/donor_location?donor_id=eq.${encodeURIComponent(existingDonor.id)}`, {
      method: 'DELETE',
      headers: { Prefer: 'return=minimal' },
    }).catch(() => {});
  } else {
    const insRes = await sbFetch('/rest/v1/donors', {
      method: 'POST',
      headers: { Prefer: 'return=representation' },
      body: { ...payload, created_at: nowIso },
    });
    savedRow = insRes.ok && Array.isArray(insRes.data) ? insRes.data[0] || null : null;
  }

  // Also clear any leftover conversation state so tapping buttons starts cleanly
  await saveSession({
    sessionKey: `wa:${profile.phone}`,
    channel: 'whatsapp',
    phone: profile.phone,
    state: 'awaiting_role',
    slots: {},
  }).catch(() => {});

  return savedRow;
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  let targets = [];

  if (args.csv) {
    targets = readTargetsFromCsv(args.csv);
  } else if (args.phone) {
    const tail = last10(args.phone);
    if (!tail || !/^[6-9]\d{9}$/.test(tail)) {
      console.error('Error: Valid 10-digit Indian mobile number is required with --phone.');
      process.exit(1);
    }
    targets = [
      {
        phone: toE164(tail),
        tail10: tail,
        name: args.name,
        dob: args.dob,
        gender: args.gender,
        bloodGroup: args.bg,
        age: args.age,
      },
    ];
  } else {
    console.error('Usage: node scripts/send_cold_outreach.js --csv sample.csv [--dry-run] | --phone 9849497911');
    process.exit(1);
  }

  targets = targets.slice(0, args.limit);
  console.log(`Loaded ${targets.length} cold-outreach target(s). dryRun=${args.dryRun}`);

  let uploadedMedia = { ok: false, mediaId: null, mimeType: 'image/jpeg', isVideo: false };
  if (!args.dryRun && args.media && fs.existsSync(args.media)) {
    const ext = path.extname(args.media).toLowerCase();
    const isVideo = ext === '.mp4';
    const mimeType = isVideo ? 'video/mp4' : ext === '.png' ? 'image/png' : 'image/jpeg';
    const up = await uploadMediaFileToMeta(args.media, mimeType);
    uploadedMedia = { ok: up.ok, mediaId: up.mediaId, mimeType, isVideo };
    console.log(
      up.ok
        ? `Uploaded visual guide (${path.basename(args.media)}) to Meta Media API cleanly.`
        : `Note: Visual guide media upload skipped/failed (${up.errorCode || up.error || 'unknown'}).`
    );
  }

  let sentCount = 0;
  let skippedOptOut = 0;
  let skippedDup = 0;
  let windowClosed = 0;
  let failedCount = 0;

  for (const rawTarget of targets) {
    const existingDonor = await findDonorByPhone(rawTarget.tail10);
    if (String(existingDonor?.away_reason || '').toLowerCase() === 'whatsapp_stop') {
      skippedOptOut += 1;
      continue;
    }

    const sentStampKey = `cold_sent:${rawTarget.tail10}`;
    if (!args.forceResend && !args.phone) {
      const prev = await getSession(sentStampKey);
      if (prev) {
        skippedDup += 1;
        continue;
      }
    }

    const coldProfile = buildColdTargetProfile(rawTarget);
    const interactivePayload = buildColdOutreachInteractivePayload(coldProfile);

    if (args.dryRun) {
      console.log(
        `\n[DRY RUN] Target: +91••••${rawTarget.tail10.slice(-4)} (existingInDb=${Boolean(existingDonor)}, targetState=pending, dobMissing=${coldProfile.dobMissing}, bgMissing=${coldProfile.bloodGroupMissing})`
      );
      console.log(interactivePayload.text);
      console.log(`Chars: ${interactivePayload.text.length}/1024`);
      console.log('Buttons:', interactivePayload.buttons.map((b) => `${b.title} (${b.title.length}ch)`).join(' | '));
      sentCount += 1;
      continue;
    }

    const savedRow = await upsertFreshColdDonorRecord(coldProfile, existingDonor);
    const profileWithId = { ...coldProfile, donorId: savedRow?.id || existingDonor?.id || null };
    await saveColdProfileSnapshot(rawTarget.phone, profileWithId);

    const toDigits = toWhatsAppDigits(rawTarget.phone);
    let result;
    if (args.template) {
      const tplObj = {
        name: args.template,
        languageCode: args.templateLang,
        parameters: [
          profileWithId.name,
          profileWithId.phone,
          profileWithId.dobDisplay
            ? `${profileWithId.age} yrs (${profileWithId.dobDisplay})`
            : (profileWithId.age ? `${profileWithId.age} yrs` : 'Not provided'),
          profileWithId.gender || 'Not provided',
          profileWithId.bloodGroup || 'Not confirmed',
        ],
      };
      if (uploadedMedia.ok && uploadedMedia.mediaId) {
        if (uploadedMedia.isVideo) tplObj.headerVideo = { id: uploadedMedia.mediaId };
        else tplObj.headerImage = { id: uploadedMedia.mediaId };
      } else {
        tplObj.headerImage = { link: 'https://bloodnorms.vercel.app/assets/bloodnorms_agent_guide.jpg' };
      }
      result = await sendWhatsAppMessage(toDigits, {
        template: tplObj,
        eventType: 'cold_outreach_template',
      });
    } else {
      if (uploadedMedia.ok && uploadedMedia.mediaId) {
        const mediaPayload = uploadedMedia.isVideo
          ? { video: { id: uploadedMedia.mediaId }, eventType: 'cold_outreach_video_guide' }
          : { image: { id: uploadedMedia.mediaId }, eventType: 'cold_outreach_image_guide' };
        await sendWhatsAppMessage(toDigits, mediaPayload);
        await sleep(650);
      }
      result = await sendWhatsAppMessage(toDigits, interactivePayload);
    }

    if (result?.ok) {
      sentCount += 1;
      await saveSession({
        sessionKey: sentStampKey,
        channel: 'whatsapp',
        phone: rawTarget.phone,
        state: 'cold_sent',
        slots: { sentAt: Date.now(), messageId: result.messageId || null },
        ttlMinutes: 60 * 24 * 60,
      }).catch(() => {});
      console.log(`SENT -> +91••••${rawTarget.tail10.slice(-4)} (state=pending uploaded, messageId=${result.messageId || 'ok'})`);
    } else if (result?.errorCode === 131047 || result?.errorCode === 131026) {
      windowClosed += 1;
      console.log(
        `SKIPPED (+91••••${rawTarget.tail10.slice(-4)}): Meta 24h window closed (${result.errorCode}) — configure --template for cold outreach outside 24h.`
      );
    } else {
      failedCount += 1;
      console.error(`FAILED -> +91••••${rawTarget.tail10.slice(-4)} (${result?.errorCode || result?.error})`);
    }

    if (targets.length > 1) await sleep(args.delayMs);
  }

  console.log(
    `\nCold-Outreach Summary: sent=${sentCount}, windowClosed131047=${windowClosed}, skippedOptOut=${skippedOptOut}, skippedDuplicate=${skippedDup}, failed=${failedCount}`
  );
  if (failedCount > 0) process.exit(1);
}

main().catch((err) => {
  console.error('Fatal cold-outreach error:', err);
  process.exit(1);
});
