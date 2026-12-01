// ============================================================================
// BloodNorms | api/_lib/supabase.js
// Service-role PostgREST & RPC client, session persistence, and telemetry logs
// ============================================================================

const { maskPhone, toE164 } = require('./phone');

function getConfig() {
  const url =
    (process.env.SUPABASE_URL || '').trim() ||
    'https://ixrborkhofxlxbedpang.supabase.co';
  const key = (process.env.SUPABASE_SERVICE_ROLE_KEY || '').trim();
  return { url, key };
}

function getHeaders(extra = {}) {
  const { key } = getConfig();
  return {
    apikey: key,
    Authorization: `Bearer ${key}`,
    'Content-Type': 'application/json',
    ...extra,
  };
}

/**
 * Executes an authenticated Supabase REST/RPC request using the service role key.
 */
async function sbFetch(path, options = {}) {
  const { url, key } = getConfig();
  if (!key) {
    return { ok: false, status: 500, data: null, error: 'Missing SUPABASE_SERVICE_ROLE_KEY' };
  }
  try {
    const res = await fetch(`${url}${path}`, {
      method: options.method || 'GET',
      headers: getHeaders(options.headers || {}),
      body: options.body !== undefined ? JSON.stringify(options.body) : undefined,
    });
    const text = await res.text();
    let data = null;
    if (text) {
      try {
        data = JSON.parse(text);
      } catch (_) {
        data = text;
      }
    }
    return { ok: res.ok, status: res.status, data };
  } catch (err) {
    return { ok: false, status: 0, data: null, error: String(err) };
  }
}

async function sbRpc(fnName, params = {}) {
  return sbFetch(`/rest/v1/rpc/${fnName}`, {
    method: 'POST',
    body: params,
  });
}

/**
 * Fetches an active inbound session by deterministic sessionKey (e.g. wa:+91... or call:CA...).
 */
async function getSession(sessionKey) {
  if (!sessionKey) return null;
  const nowIso = new Date().toISOString();
  const res = await sbFetch(
    `/rest/v1/inbound_sessions?session_key=eq.${encodeURIComponent(sessionKey)}&expires_at=gt.${encodeURIComponent(nowIso)}&limit=1`
  );
  if (res.ok && Array.isArray(res.data) && res.data.length > 0) {
    return res.data[0];
  }
  return null;
}

/**
 * Atomically upserts an inbound session row keyed on session_key.
 */
async function saveSession({
  sessionKey,
  channel,
  phone,
  state,
  slots = {},
  requestId = null,
  language = 'en',
  identityState = 'verified',
  ttlMinutes = 60,
}) {
  const phoneE164 = toE164(phone) || '+910000000000';
  const payload = {
    session_key: sessionKey,
    channel,
    phone_e164: phoneE164,
    language,
    state,
    slots,
    identity_state: identityState,
    request_id: requestId || null,
    updated_at: new Date().toISOString(),
    expires_at: new Date(Date.now() + ttlMinutes * 60 * 1000).toISOString(),
  };

  return sbFetch('/rest/v1/inbound_sessions?on_conflict=session_key', {
    method: 'POST',
    headers: {
      Prefer: 'resolution=merge-duplicates,return=representation',
    },
    body: payload,
  });
}

/**
 * Records a WhatsApp or SMS event in public.message_events with masked PII.
 */
async function logMessageEvent({
  channel = 'whatsapp',
  direction = 'outbound',
  phone,
  eventType,
  status = 'sent',
  payloadMeta = {},
}) {
  return sbFetch('/rest/v1/message_events', {
    method: 'POST',
    headers: { Prefer: 'return=minimal' },
    body: {
      channel,
      direction,
      phone_masked: maskPhone(phone),
      event_type: eventType,
      status,
      payload_meta: payloadMeta,
    },
  });
}

/**
 * Upserts a voice call telemetry record in public.voice_calls (no audio/transcripts stored).
 */
async function upsertVoiceCall({
  callSid,
  phone,
  direction,
  mode = 'ivr',
  language = 'en',
  durationSeconds = 0,
  outcome = 'initiated',
  toolCallsCount = 0,
  meta = {},
}) {
  if (!callSid) return null;
  const dur = Math.max(0, Number(durationSeconds) || 0);
  const estCost = +((dur > 0 ? Math.ceil(dur / 60) : 0) * 1.8).toFixed(2);
  return sbFetch('/rest/v1/voice_calls?on_conflict=call_sid', {
    method: 'POST',
    headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
    body: {
      call_sid: callSid,
      phone_masked: maskPhone(phone),
      direction,
      mode,
      language,
      duration_seconds: dur,
      outcome,
      tool_calls_count: toolCallsCount,
      estimated_cost_inr: estCost,
      meta,
    },
  });
}

module.exports = {
  getConfig,
  sbFetch,
  sbRpc,
  getSession,
  saveSession,
  logMessageEvent,
  upsertVoiceCall,
};
