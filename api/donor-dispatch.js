// ============================================================================
// BloodNorms | api/donor-dispatch.js
// Real Dual-Channel Emergency Dispatcher & Cross-Channel Confirmation Sync
// Callable both via require('./donor-dispatch') and HTTP POST /api/donor-dispatch
// ============================================================================

const { sbFetch, sbRpc, upsertVoiceCall } = require('./_lib/supabase');
const { toE164, toWhatsAppDigits, last10 } = require('./_lib/phone');
const { createOutboundCall, cancelOrEndCall, getTwilioConfig, warmTts } = require('./_lib/twilio');
const { parseYesNo } = require('./_lib/ai-parser');
const { sendWhatsAppMessage } = require('./whatsapp-sender');

const MAX_ACTIVE_DONORS_TARGET = 3;
const WAVE_FANOUT_LIMIT = 5;

function getCompatibleDonorGroups(bloodGroup, allowCompatible = true) {
  if (!allowCompatible) return [bloodGroup];
  const map = {
    'O-': ['O-'],
    'O+': ['O+', 'O-'],
    'A-': ['A-', 'O-'],
    'A+': ['A+', 'A-', 'O+', 'O-'],
    'B-': ['B-', 'O-'],
    'B+': ['B+', 'B-', 'O+', 'O-'],
    'AB-': ['AB-', 'A-', 'B-', 'O-'],
    'AB+': ['A+', 'A-', 'B+', 'B-', 'O+', 'O-', 'AB+', 'AB-'],
  };
  return map[bloodGroup] || [bloodGroup];
}

async function fetchRequestById(requestId) {
  const res = await sbFetch(`/rest/v1/requests?id=eq.${encodeURIComponent(requestId)}&limit=1`);
  if (res.ok && Array.isArray(res.data) && res.data.length > 0) {
    return res.data[0];
  }
  return null;
}

/**
 * Compares two Indian/E.164 phone numbers using their last 10 digits.
 */
function isSamePhone(a, b) {
  const ta = last10(a);
  const tb = last10(b);
  return Boolean(ta && tb && ta.length >= 10 && tb.length >= 10 && ta === tb);
}

/**
 * True when the candidate donor is the requester themselves (same phone/WhatsApp or user_id).
 */
function isSelfDonorForRequest(donor, request) {
  if (!donor || !request) return false;
  if (request.requester_id && donor.user_id && request.requester_id === donor.user_id) {
    return true;
  }
  const reqPhone = request.requester_phone;
  if (!reqPhone) return false;
  return isSamePhone(donor.phone, reqPhone) || isSamePhone(donor.whatsapp_number, reqPhone);
}

/**
 * Syncs true contacted & accepted counts on public.requests from request_contacts.
 */
async function syncRequestCounters(requestId, targetAcceptedCap = MAX_ACTIVE_DONORS_TARGET) {
  const res = await sbFetch(
    `/rest/v1/request_contacts?request_id=eq.${encodeURIComponent(requestId)}&select=id,status`
  );
  const rows = res.ok && Array.isArray(res.data) ? res.data : [];
  const totalContacted = rows.length;
  const acceptedCount = rows.filter((r) =>
    ['accepted', 'on_the_way', 'arrived', 'donated'].includes(r.status)
  ).length;

  const isMax = acceptedCount >= targetAcceptedCap;
  await sbFetch(`/rest/v1/requests?id=eq.${encodeURIComponent(requestId)}`, {
    method: 'PATCH',
    headers: { Prefer: 'return=minimal' },
    body: {
      donors_contacted: totalContacted,
      donors_accepted: acceptedCount,
      status: isMax ? 'enough_donors' : 'searching',
      updated_at: new Date().toISOString(),
    },
  });

  return { totalContacted, acceptedCount, isMax };
}

/**
 * Cancels all remaining active/ringing Twilio calls for a request (except optional contactId).
 */
async function cancelRingingCallsForRequest(requestId, exceptContactId = null) {
  const res = await sbFetch(
    `/rest/v1/request_contacts?request_id=eq.${encodeURIComponent(requestId)}&status=in.(calling,contacting,queued)&select=id,call_sid`
  );
  if (!res.ok || !Array.isArray(res.data)) return 0;

  let canceledCount = 0;
  for (const row of res.data) {
    if (exceptContactId && row.id === exceptContactId) continue;
    if (row.call_sid) {
      await cancelOrEndCall(row.call_sid).catch(() => {});
      await sbFetch(`/rest/v1/request_contacts?id=eq.${row.id}`, {
        method: 'PATCH',
        headers: { Prefer: 'return=minimal' },
        body: {
          channel_status_call: 'canceled_fulfilled',
          status: 'cancelled',
          updated_at: new Date().toISOString(),
        },
      }).catch(() => {});
      canceledCount++;
    }
  }
  return canceledCount;
}

/**
 * Sends a single donor alert via BOTH Meta WhatsApp AND Twilio Outbound Call in parallel.
 */
async function notifySingleDonor({ contact, donor, request }) {
  if (isSelfDonorForRequest(donor, request)) {
    return {
      contactId: contact?.id || null,
      donorId: donor?.id || null,
      skipped: true,
      reason: 'self_donor_guard',
    };
  }
  const rawPhone = donor.whatsapp_number || donor.phone;
  const toWa = toWhatsAppDigits(rawPhone);
  const toCall = toE164(donor.phone || rawPhone);
  const donorName = donor.first_name || donor.full_name || 'Hero';
  const distKm = Number(contact.distance_km ?? contact.ring_km ?? 1.0).toFixed(1);
  const hospital = request.hospital_name || request.hospital_area || 'Nearby Hospital';
  const bloodGroup = request.blood_group || 'O+';
  const units = request.units_needed || 1;
  const twilioCfg = getTwilioConfig();

  const waPromise = (async () => {
    if (!toWa || contact.channel_status_whatsapp === 'sent') {
      return { skipped: true };
    }
    const alertText =
      `🚨 *URGENT BLOOD DONOR ALERT (${bloodGroup})* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
      `Namaste *${donorName}*! 🙏\n\n` +
      `A critical patient at *${hospital}* urgently requires *${units} unit(s) of ${bloodGroup} blood*.\n\n` +
      `• 📍 *Distance:* ~${distKm} km away\n` +
      `• 🏥 *Hospital:* ${hospital}\n` +
      `• ⏱️ *Urgency:* Immediate\n\n` +
      `📞 *You may also receive an instant confirmation call right now.* You can confirm on *either* this WhatsApp message *or* the phone call!\n\n` +
      `Can you step forward to save a life today?`;

    const waRes = await sendWhatsAppMessage(toWa, {
      text: alertText,
      eventType: 'donor_emergency_alert',
      buttons: [
        { id: `btn_accept_${request.id}`, title: '✅ Yes, I Can Donate' },
        { id: `btn_decline_${request.id}`, title: '❌ Not Available' },
      ],
      templateParameters: [donorName, hospital, bloodGroup],
    });

    await sbFetch(`/rest/v1/request_contacts?id=eq.${contact.id}`, {
      method: 'PATCH',
      headers: { Prefer: 'return=minimal' },
      body: {
        wa_message_id: waRes?.messageId || null,
        channel_status_whatsapp: waRes?.ok ? 'sent' : `failed:${waRes?.errorCode || 'err'}`,
        updated_at: new Date().toISOString(),
      },
    }).catch(() => {});

    return waRes;
  })();

  const voicePromise = (async () => {
    if (!toCall || contact.channel_status_call === 'ringing' || contact.call_sid) {
      return { skipped: true };
    }
    if (!twilioCfg.isConfigured) {
      await sbFetch(`/rest/v1/request_contacts?id=eq.${contact.id}`, {
        method: 'PATCH',
        headers: { Prefer: 'return=minimal' },
        body: {
          channel_status_call: 'twilio_not_configured',
          updated_at: new Date().toISOString(),
        },
      }).catch(() => {});
      return { ok: false, error: 'twilio_not_configured' };
    }

    const qs = `contactId=${encodeURIComponent(contact.id)}&requestId=${encodeURIComponent(request.id)}`;
    // Pre-warm Turn-0 WAV on Edge CDN while PSTN call rings so audio plays with zero delay upon pickup
    warmTts(
      `Namaste ${donorName}, this is Priya calling urgently from BloodNorms. Which language would you prefer — English, Hindi, or Telugu?`,
      'en'
    );
    const callRes = await createOutboundCall({
      to: toCall,
      webhookUrl: `${twilioCfg.baseUrl}/api/voice-donor-outbound?${qs}`,
      statusCallbackUrl: `${twilioCfg.baseUrl}/api/voice-donor-outbound?event=status&${qs}`,
    });

    if (callRes.ok && callRes.callSid) {
      await upsertVoiceCall({
        callSid: callRes.callSid,
        phone: toCall,
        direction: 'outbound',
        mode: 'voice_ai',
        language: 'en',
        outcome: callRes.status || 'initiated',
        meta: { request_id: request.id, contact_id: contact.id, donor_id: donor.id },
      }).catch(() => {});
    }

    await sbFetch(`/rest/v1/request_contacts?id=eq.${contact.id}`, {
      method: 'PATCH',
      headers: { Prefer: 'return=minimal' },
      body: {
        call_sid: callRes?.callSid || null,
        channel_status_call: callRes?.ok ? 'ringing' : `failed:${callRes?.status || 'err'}`,
        updated_at: new Date().toISOString(),
      },
    }).catch(() => {});

    return callRes;
  })();

  const [waResult, voiceResult] = await Promise.allSettled([waPromise, voicePromise]);
  return {
    contactId: contact.id,
    donorId: donor.id,
    whatsapp: waResult.status === 'fulfilled' ? waResult.value : { ok: false },
    voice: voiceResult.status === 'fulfilled' ? voiceResult.value : { ok: false },
  };
}

/**
 * Matches eligible donors & dispatches real WhatsApp + Voice calls for a request.
 */
async function dispatchEmergency(requestId, options = {}) {
  const req = await fetchRequestById(requestId);
  if (!req || ['cancelled', 'fulfilled', 'expired'].includes(req.status)) {
    return { ok: false, reason: 'request_not_active', contacted: 0 };
  }

  const radiusKm = Number(options.radiusKm || req.current_ring_km || 30.0);
  const allowCompatible = req.allow_compatible !== false;

  // 1. Ensure request_contacts rows exist for newly matched donors (up to wave limit)
  const existingRes = await sbFetch(
    `/rest/v1/request_contacts?request_id=eq.${encodeURIComponent(requestId)}&select=donor_id`
  );
  const existingDonorIds = new Set(
    (existingRes.ok && Array.isArray(existingRes.data) ? existingRes.data : []).map((r) => r.donor_id)
  );

  // Strict Pan-India geospatial match via PostGIS / Haversine RPC (never pull out-of-range donors!)
  let candidates = [];
  if (Number.isFinite(Number(req.hospital_lat)) && Number.isFinite(Number(req.hospital_lng))) {
    const matchedRpc = await sbRpc('find_nearby_eligible_donors', {
      p_hospital_lat: Number(req.hospital_lat),
      p_hospital_lng: Number(req.hospital_lng),
      p_blood_group: req.blood_group || 'O+',
      p_allow_compatible: allowCompatible,
      p_radius_km: radiusKm,
    });
    if (matchedRpc.ok && Array.isArray(matchedRpc.data)) {
      candidates = matchedRpc.data;
    }
  }

  // Never alert/dispatch to the requester's own registered donor profile (same phone/WhatsApp or user_id)
  if (candidates.length > 0 && (req.requester_phone || req.requester_id)) {
    const candidateIds = candidates.map((d) => d.donor_id).filter(Boolean);
    if (candidateIds.length > 0) {
      const donorMetaRes = await sbFetch(
        `/rest/v1/donors?id=in.(${candidateIds.map(encodeURIComponent).join(',')})&select=id,phone,whatsapp_number,user_id`
      );
      if (donorMetaRes.ok && Array.isArray(donorMetaRes.data)) {
        const donorMetaById = new Map(donorMetaRes.data.map((row) => [row.id, row]));
        candidates = candidates.filter((d) => {
          const meta = donorMetaById.get(d.donor_id);
          return !meta || !isSelfDonorForRequest(meta, req);
        });
      }
    }
  }

  const freshDonors = candidates
    .filter((d) => !existingDonorIds.has(d.donor_id))
    .slice(0, WAVE_FANOUT_LIMIT);

  if (freshDonors.length > 0) {
    const rowsToInsert = freshDonors.map((d) => ({
      request_id: requestId,
      donor_id: d.donor_id,
      ring_km: radiusKm,
      wave_no: radiusKm > 5 ? 2 : 1,
      distance_km: Number(d.distance_km ?? 1.5).toFixed(1),
      status: 'calling',
      final_status: 'queued',
      channel_used: 'whatsapp_and_voice',
      channel_status_whatsapp: 'pending',
      channel_status_call: 'pending',
      donation_code: `${Math.floor(100000 + Math.random() * 900000)}`,
      contacted_at: new Date().toISOString(),
    }));

    await sbFetch('/rest/v1/request_contacts', {
      method: 'POST',
      headers: { Prefer: 'return=minimal' },
      body: rowsToInsert,
    });
  }

  // 2. Load any contacts that still have pending WhatsApp or Call notifications
  const pendingRes = await sbFetch(
    `/rest/v1/request_contacts?request_id=eq.${encodeURIComponent(requestId)}&status=in.(calling,contacting,queued)&select=*,donors(id,first_name,full_name,blood_group,phone,whatsapp_number,user_id)`
  );
  const contacts = pendingRes.ok && Array.isArray(pendingRes.data) ? pendingRes.data : [];

  // Prune any stray self-donor contact row so requester is never contacted or counted
  const selfContactIds = contacts
    .filter((c) => c.donors && isSelfDonorForRequest(c.donors, req))
    .map((c) => c.id)
    .filter(Boolean);
  if (selfContactIds.length > 0) {
    await sbFetch(
      `/rest/v1/request_contacts?id=in.(${selfContactIds.map(encodeURIComponent).join(',')})`,
      { method: 'DELETE', headers: { Prefer: 'return=minimal' } }
    ).catch(() => {});
  }

  const toDispatch = contacts.filter(
    (c) =>
      c.donors &&
      !isSelfDonorForRequest(c.donors, req) &&
      (c.channel_status_whatsapp === 'pending' || c.channel_status_call === 'pending')
  );

  const dispatches = await Promise.all(
    toDispatch.map((contact) =>
      notifySingleDonor({
        contact,
        donor: contact.donors,
        request: req,
      })
    )
  );

  const counters = await syncRequestCounters(requestId);
  return {
    ok: true,
    requestId,
    dispatchedNow: dispatches.length,
    totalContacted: counters.totalContacted,
    acceptedCount: counters.acceptedCount,
    results: dispatches,
  };
}

/**
 * Unified confirmation handler for BOTH WhatsApp and Twilio Voice.
 * Guarantees idempotent status updates and instant cross-channel confirmation/cancellation.
 */
async function confirmContactByChannel({
  contactId,
  requestId,
  decision, // 'accepted' | 'declined' | 'ineligible'
  channel,  // 'voice' | 'whatsapp' | 'app'
  answers = null,
}) {
  const res = await sbFetch(
    `/rest/v1/request_contacts?id=eq.${encodeURIComponent(contactId)}&select=*,requests(*),donors(id,first_name,full_name,blood_group,phone,whatsapp_number,user_id)&limit=1`
  );
  if (!res.ok || !Array.isArray(res.data) || res.data.length === 0) {
    return { ok: false, reason: 'contact_not_found' };
  }

  const contact = res.data[0];
  const req = contact.requests || {};
  const donor = contact.donors || {};
  if (isSelfDonorForRequest(donor, req)) {
    return { ok: false, reason: 'self_donor_guard' };
  }
  const resolvedRequestId = requestId || contact.request_id;
  const code = contact.donation_code || `${Math.floor(100000 + Math.random() * 900000)}`;
  const donorName = donor.first_name || donor.full_name || 'Hero';

  // Anti-confusion guard: already decided on another channel!
  if (['accepted', 'declined', 'ineligible', 'on_the_way', 'arrived', 'donated'].includes(contact.status)) {
    return {
      ok: true,
      alreadyDecided: true,
      priorChannel: contact.confirmed_channel || 'another channel',
      status: contact.status,
      code,
      contact,
      donor,
      request: req,
    };
  }

  const nowIso = new Date().toISOString();
  const patch = {
    status: decision,
    final_status: decision,
    confirmed_channel: channel,
    decided_at: nowIso,
    updated_at: nowIso,
    donation_code: code,
  };

  if (decision === 'accepted') {
    patch.accepted_at = nowIso;
    patch.consent_share_phone = true;
  }
  if (answers) {
    patch.answers_json = answers;
  }
  if (channel === 'voice') {
    patch.channel_status_call = `confirmed_${decision}`;
  } else if (channel === 'whatsapp') {
    patch.channel_status_whatsapp = `confirmed_${decision}`;
  }

  await sbFetch(`/rest/v1/request_contacts?id=eq.${contact.id}`, {
    method: 'PATCH',
    headers: { Prefer: 'return=minimal' },
    body: patch,
  });

  // Update parent request counters first so requester notification has exact accepted count
  const counters = await syncRequestCounters(resolvedRequestId);
  const parallelSideEffects = [];

  // CROSS-CHANNEL SYNC #1: Confirmed or declined on PHONE CALL -> Send WhatsApp acknowledgment!
  if (channel === 'voice') {
    const toDonorWa = toWhatsAppDigits(donor.whatsapp_number || donor.phone);
    if (toDonorWa) {
      let waFollowup;
      if (decision === 'accepted') {
        waFollowup =
          `✅ *THANK YOU FOR CONFIRMING ON THE CALL!* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
          `Hi *${donorName}*, we received your confirmation over our phone call just now — *you do NOT need to reply to the earlier WhatsApp alert message.*\n\n` +
          `• 🏥 *Destination:* ${req.hospital_name || 'Hospital'}\n` +
          `• 🔢 *Your Donor OTP Pass:* *${code}*\n` +
          `• 📞 *Family / Requester Phone:* ${req.requester_phone || process.env.EMERGENCY_HELPLINE_PHONE || '+919849497911'}\n\n` +
          `📱 *Live Navigation & Tracking:*\n` +
          `👉 https://bloodnorms.vercel.app/#/track/${resolvedRequestId}\n\n` +
          `Please proceed safely. You are saving a life! 🙏`;
      } else {
        waFollowup =
          `🙏 *THANK YOU FOR ANSWERING OUR CALL!*\n━━━━━━━━━━━━━━━━━━━━\n` +
          `Hi *${donorName}*, we recorded your response from our phone call just now — *no further reply is needed on the earlier WhatsApp alert.* We are alerting another nearby donor. Take care!`;
      }

      parallelSideEffects.push(
        sendWhatsAppMessage(toDonorWa, {
          text: waFollowup,
          eventType: `voice_sync_${decision}`,
        })
          .then(() =>
            sbFetch(`/rest/v1/request_contacts?id=eq.${contact.id}`, {
              method: 'PATCH',
              headers: { Prefer: 'return=minimal' },
              body: { channel_status_whatsapp: `synced_call_${decision}` },
            })
          )
          .catch(() => {})
      );
    }
  }

  // CROSS-CHANNEL SYNC #2: Confirmed or declined on WHATSAPP or APP -> Cancel still-ringing phone call!
  if (channel !== 'voice' && contact.call_sid) {
    parallelSideEffects.push(
      cancelOrEndCall(contact.call_sid)
        .then(() =>
          sbFetch(`/rest/v1/request_contacts?id=eq.${contact.id}`, {
            method: 'PATCH',
            headers: { Prefer: 'return=minimal' },
            body: { channel_status_call: `canceled_${channel}_first` },
          })
        )
        .catch(() => {})
    );
  }

  // If ACCEPTED -> notify Requester on WhatsApp + cancel remaining ringing calls if 3 accepted!
  if (decision === 'accepted') {
    if (counters.isMax) {
      parallelSideEffects.push(cancelRingingCallsForRequest(resolvedRequestId, contact.id).catch(() => {}));
    }

    if (req.requester_phone) {
      const toReq = toWhatsAppDigits(req.requester_phone);
      const viaLabel = channel === 'voice' ? 'Phone Call' : channel === 'whatsapp' ? 'WhatsApp' : 'App';
      const reqPayload = counters.isMax
        ? {
            text:
              `🛑 *SEARCH COMPLETE: ${counters.acceptedCount} DONORS CONFIRMED!* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
              `Donor *${donorName}* (${donor.blood_group || req.blood_group}) confirmed via *${viaLabel}*!\n\n` +
              `• 🔢 *OTP Pass:* *${code}*\n` +
              `• 📞 *Direct Call:* ${donor.phone}\n\n` +
              `📱 *Live Radar:* https://bloodnorms.vercel.app/#/track/${resolvedRequestId}`,
            buttons: [
              { id: `btn_search_stop_${resolvedRequestId}`, title: '🛑 Keep Stopped' },
              { id: `btn_search_more_${resolvedRequestId}`, title: '🔍 Search More' },
            ],
          }
        : {
            text:
              `🎉 *DONOR CONFIRMED (${counters.acceptedCount}/${MAX_ACTIVE_DONORS_TARGET})!* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
              `Volunteer donor *${donorName}* (${donor.blood_group || req.blood_group}) confirmed via *${viaLabel}* and is on the way!\n\n` +
              `• 🔢 *Verification Code:* *${code}*\n` +
              `• 📞 *Direct Call:* ${donor.phone}\n\n` +
              `📱 *Live Radar & Route:*\n👉 https://bloodnorms.vercel.app/#/track/${resolvedRequestId}`,
            buttons: [{ id: `btn_search_stop_${resolvedRequestId}`, title: '🛑 Stop Searching' }],
          };
      parallelSideEffects.push(sendWhatsAppMessage(toReq, reqPayload).catch(() => {}));
    }
  }

  if (parallelSideEffects.length > 0) {
    await Promise.allSettled(parallelSideEffects);
  }

  return {
    ok: true,
    alreadyDecided: false,
    status: decision,
    code,
    contact,
    donor,
    request: req,
    counters,
  };
}

/**
 * Processes an incoming WhatsApp donor alert reply (Accept / Screening / Decline).
 */
async function handleDonorResponse(fromPhone, messageObj) {
  const tail10 = last10(fromPhone);
  let text = '';
  let buttonId = '';
  if (messageObj.type === 'interactive' && messageObj.interactive?.button_reply) {
    buttonId = messageObj.interactive.button_reply.id || '';
    text = messageObj.interactive.button_reply.title || '';
  } else if (typeof messageObj.text === 'string') {
    text = messageObj.text;
  } else if (messageObj.text?.body) {
    text = messageObj.text.body;
  }
  text = text.trim();
  const textUpper = text.toUpperCase();

  const isDecline =
    buttonId.startsWith('btn_decline_') ||
    buttonId.startsWith('btn_not_eligible_') ||
    /NOT AVAILABLE|NOT ELIGIBLE|DECLINE|CANNOT|DONATED RECENTLY|కాదు|नहीं/i.test(textUpper);
  const isEligible =
    !isDecline &&
    (buttonId.startsWith('btn_eligible_') ||
      /(^|\b)(ELIGIBLE|YES ELIGIBLE|I AM ELIGIBLE|FIT TO DONATE|YES I AM FIT|I AM FIT|IM FIT)($|\b)/i.test(textUpper.replace(/[^A-Z0-9\s]/g, ' ')));
  const isAccept =
    !isDecline &&
    !isEligible &&
    (buttonId.startsWith('btn_accept_') ||
      /CAN DONATE|I CAN DONATE|YES, I CAN|WANT TO DONATE/i.test(textUpper));

  if (!isAccept && !isEligible && !isDecline) return null;
  const targetRequestId = buttonId.replace(/^btn_(accept|eligible|decline|not_eligible)_/, '');

  const dRes = await sbFetch(
    `/rest/v1/donors?or=(phone.ilike.*${tail10}*,whatsapp_number.ilike.*${tail10}*)&select=id,first_name,full_name,blood_group,phone,whatsapp_number,user_id&limit=1`
  );
  const donor = dRes.ok && Array.isArray(dRes.data) && dRes.data.length > 0 ? dRes.data[0] : null;
  if (!donor) return null;

  let query = `/rest/v1/request_contacts?donor_id=eq.${donor.id}&order=created_at.desc&limit=1&select=*,requests(*)`;
  if (targetRequestId && targetRequestId !== buttonId) {
    query = `/rest/v1/request_contacts?donor_id=eq.${donor.id}&request_id=eq.${encodeURIComponent(targetRequestId)}&order=created_at.desc&limit=1&select=*,requests(*)`;
  }
  const cRes = await sbFetch(query);
  if (!cRes.ok || !Array.isArray(cRes.data) || cRes.data.length === 0) return null;
  const contact = cRes.data[0];
  if (isSelfDonorForRequest(donor, contact.requests)) {
    return null;
  }
  const donorName = donor.first_name || 'Hero';

  // Guard if already confirmed on the phone call!
  if (contact.status === 'accepted') {
    return {
      text:
        `✅ Your confirmation ${contact.confirmed_channel === 'voice' ? 'from our phone call ' : ''}is already active, *${donorName}*! 🩸\n\n` +
        `• 🔢 *Your Donor OTP Pass:* *${contact.donation_code}*\n` +
        `• 🏥 *Hospital:* ${contact.requests?.hospital_name || 'Hospital'}\n` +
        `📱 *Live Route:* https://bloodnorms.vercel.app/#/track/${contact.request_id}`,
    };
  }
  if (contact.status === 'declined' || contact.status === 'ineligible') {
    return {
      text: `🙏 Your unavailability ${contact.confirmed_channel === 'voice' ? 'from our phone call ' : ''}is already noted, *${donorName}*. Thank you!`,
    };
  }

  if (isDecline) {
    const decision = buttonId.startsWith('btn_not_eligible_') ? 'ineligible' : 'declined';
    await confirmContactByChannel({
      contactId: contact.id,
      requestId: contact.request_id,
      decision,
      channel: 'whatsapp',
    });
    return {
      text: `Thank you for putting patient safety first, *${donorName}*! 🙏\n\nWe will alert another nearby donor right away. Take care!`,
    };
  }

  if (isAccept) {
    // Cancel still-ringing outbound phone call as soon as donor taps Accept on WhatsApp!
    if (contact.call_sid) {
      await cancelOrEndCall(contact.call_sid).catch(() => {});
    }
    await sbFetch(`/rest/v1/request_contacts?id=eq.${contact.id}`, {
      method: 'PATCH',
      headers: { Prefer: 'return=minimal' },
      body: {
        status: 'screening',
        channel_status_whatsapp: 'screening',
        channel_status_call: contact.call_sid ? 'canceled_whatsapp_first' : contact.channel_status_call,
        updated_at: new Date().toISOString(),
      },
    });
    return {
      text:
        `🙏 *Thank you for stepping forward, ${donorName}!* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
        `Before we issue your official hospital pass, please confirm one quick safety check:\n\n` +
        `🩺 *Are you feeling well today?* (No active fever, cold, antibiotics, or alcohol in the past 24 hrs)\n\n` +
        `Are you ready to donate today?`,
      buttons: [
        { id: `btn_eligible_${contact.request_id}`, title: '✅ Yes, I Am Fit' },
        { id: `btn_not_eligible_${contact.request_id}`, title: '❌ Not Fit Today' },
      ],
    };
  }

  if (isEligible) {
    const res = await confirmContactByChannel({
      contactId: contact.id,
      requestId: contact.request_id,
      decision: 'accepted',
      channel: 'whatsapp',
    });
    return {
      text:
        `🎉 *DONOR PASS CONFIRMED! You are saving a life!* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
        `Confirmation dispatched to the patient's family & hospital!\n\n` +
        `• 🏥 *Destination:* ${res.request?.hospital_name || 'Hospital'}\n` +
        `• 🔢 *Your Donor OTP Pass:* *${res.code}*\n` +
        `• 📞 *Family / Requester:* ${res.request?.requester_phone || process.env.EMERGENCY_HELPLINE_PHONE || '+919849497911'}\n\n` +
        `📱 *Live Navigation & Route:*\n👉 https://bloodnorms.vercel.app/#/track/${contact.request_id}`,
    };
  }

  return null;
}

async function alertNearbyDonors(requestId, bloodGroup, km = 30.0) {
  const res = await dispatchEmergency(requestId, { radiusKm: km, bloodGroup });
  return res.totalContacted || 0;
}

async function expandSearchRadius(requestId, km) {
  await sbFetch(`/rest/v1/requests?id=eq.${encodeURIComponent(requestId)}`, {
    method: 'PATCH',
    headers: { Prefer: 'return=minimal' },
    body: { current_ring_km: km, updated_at: new Date().toISOString() },
  });
  return dispatchEmergency(requestId, { radiusKm: km });
}

async function stopSearch(requestId) {
  await cancelRingingCallsForRequest(requestId).catch(() => {});
  await sbFetch(`/rest/v1/requests?id=eq.${encodeURIComponent(requestId)}`, {
    method: 'PATCH',
    headers: { Prefer: 'return=minimal' },
    body: {
      status: 'fulfilled',
      outcome: 'stopped_by_requester',
      closed_at: new Date().toISOString(),
      updated_at: new Date().toISOString(),
    },
  });
}

async function resumeSearch(requestId) {
  await sbFetch(`/rest/v1/requests?id=eq.${encodeURIComponent(requestId)}`, {
    method: 'PATCH',
    headers: { Prefer: 'return=minimal' },
    body: { status: 'searching', current_ring_km: 30.0, updated_at: new Date().toISOString() },
  });
  return dispatchEmergency(requestId, { radiusKm: 30.0 });
}

async function updatePatientDetails(requestId, patch) {
  await sbFetch(`/rest/v1/requests?id=eq.${encodeURIComponent(requestId)}`, {
    method: 'PATCH',
    headers: { Prefer: 'return=minimal' },
    body: { ...patch, updated_at: new Date().toISOString() },
  });
}

/**
 * Vercel HTTP Serverless Endpoint: POST /api/donor-dispatch
 * Supports Flutter app requests: { action: 'dispatch' | 'widen' | 'stop' | 'sync_accept', requestId, contactId?, donorId?, radiusKm? }
 */
async function handler(req, res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');

  if (req.method === 'OPTIONS') {
    return res.status(204).end();
  }
  if (req.method !== 'POST') {
    return res.status(405).json({ ok: false, error: 'Method Not Allowed' });
  }

  try {
    const body = typeof req.body === 'string' ? JSON.parse(req.body || '{}') : req.body || {};
    const action = body.action || 'dispatch';
    const requestId = body.requestId;

    if (!requestId) {
      return res.status(400).json({ ok: false, error: 'Missing requestId' });
    }

    if (action === 'stop') {
      await stopSearch(requestId);
      return res.status(200).json({ ok: true, action: 'stop', requestId });
    }

    if (action === 'widen') {
      const result = await expandSearchRadius(requestId, Number(body.radiusKm) || 30.0);
      return res.status(200).json(result);
    }

    if (action === 'sync_accept' && body.donorId) {
      const lookup = await sbFetch(
        `/rest/v1/request_contacts?request_id=eq.${encodeURIComponent(requestId)}&donor_id=eq.${encodeURIComponent(body.donorId)}&select=id&limit=1`
      );
      if (lookup.ok && Array.isArray(lookup.data) && lookup.data.length > 0) {
        const result = await confirmContactByChannel({
          contactId: lookup.data[0].id,
          requestId,
          decision: 'accepted',
          channel: 'app',
        });
        return res.status(200).json({ ok: true, action: 'sync_accept', code: result.code });
      }
      return res.status(200).json({ ok: true, action: 'sync_accept', note: 'no_existing_contact' });
    }

    const result = await dispatchEmergency(requestId, { radiusKm: Number(body.radiusKm) || 30.0 });
    return res.status(200).json(result);
  } catch (err) {
    console.error('[donor-dispatch HTTP error]', err);
    return res.status(500).json({ ok: false, error: String(err) });
  }
}

Object.assign(handler, {
  dispatchEmergency,
  notifySingleDonor,
  alertNearbyDonors,
  confirmContactByChannel,
  handleDonorResponse,
  cancelRingingCallsForRequest,
  expandSearchRadius,
  stopSearch,
  resumeSearch,
  updatePatientDetails,
  parseYesNo,
  isSamePhone,
  isSelfDonorForRequest,
});

module.exports = handler;
