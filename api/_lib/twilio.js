// ============================================================================
// BloodNorms | api/_lib/twilio.js
// Real Twilio Programmable Voice REST Client & TwiML Generator (Zero Mocks)
// ============================================================================

const { toE164 } = require('./phone');

function getTwilioConfig() {
  const accountSid = (process.env.TWILIO_ACCOUNT_SID || '').trim();
  const authToken = (process.env.TWILIO_AUTH_TOKEN || '').trim();
  const fromNumber = (process.env.TWILIO_PHONE_NUMBER || '').trim();
  const baseUrl =
    (process.env.PUBLIC_BASE_URL || process.env.BLOODNORMS_API_URL || '').trim().replace(/\/+$/, '') ||
    (process.env.VERCEL_PROJECT_PRODUCTION_URL
      ? `https://${process.env.VERCEL_PROJECT_PRODUCTION_URL}`
      : '') ||
    'https://bloodnorms.vercel.app';

  return {
    accountSid,
    authToken,
    fromNumber,
    baseUrl,
    isConfigured: Boolean(accountSid && authToken && fromNumber),
  };
}

function getAuthHeader(accountSid, authToken) {
  return `Basic ${Buffer.from(`${accountSid}:${authToken}`).toString('base64')}`;
}

/**
 * Initiates a real outbound PSTN call via Twilio Calls API.
 */
async function createOutboundCall({
  to,
  webhookUrl,
  statusCallbackUrl,
  timeoutSeconds = 35,
}) {
  const cfg = getTwilioConfig();
  if (!cfg.isConfigured) {
    return {
      ok: false,
      error: 'Twilio not configured (missing TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN, or TWILIO_PHONE_NUMBER)',
    };
  }

  const toNormalized = toE164(to);
  if (!toNormalized) {
    return { ok: false, error: `Invalid destination phone: ${to}` };
  }

  const params = new URLSearchParams();
  params.append('To', toNormalized);
  params.append('From', cfg.fromNumber);
  params.append('Url', webhookUrl);
  params.append('Method', 'POST');
  params.append('Timeout', String(timeoutSeconds));
  if (statusCallbackUrl) {
    params.append('StatusCallback', statusCallbackUrl);
    params.append('StatusCallbackMethod', 'POST');
    for (const ev of ['initiated', 'ringing', 'answered', 'completed']) {
      params.append('StatusCallbackEvent', ev);
    }
  }

  try {
    const res = await fetch(
      `https://api.twilio.com/2010-04-01/Accounts/${cfg.accountSid}/Calls.json`,
      {
        method: 'POST',
        headers: {
          Authorization: getAuthHeader(cfg.accountSid, cfg.authToken),
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: params.toString(),
      }
    );
    const data = await res.json();
    if (!res.ok) {
      return { ok: false, status: res.status, error: data?.message || JSON.stringify(data), raw: data };
    }
    return { ok: true, callSid: data.sid, status: data.status, raw: data };
  } catch (err) {
    return { ok: false, error: String(err) };
  }
}

/**
 * Cancels a ringing call or ends an active call immediately via Twilio REST API.
 */
async function cancelOrEndCall(callSid) {
  const cfg = getTwilioConfig();
  if (!cfg.isConfigured || !callSid) return { ok: false };

  const tryUpdate = async (statusVal) => {
    const params = new URLSearchParams();
    params.append('Status', statusVal);
    const res = await fetch(
      `https://api.twilio.com/2010-04-01/Accounts/${cfg.accountSid}/Calls/${encodeURIComponent(callSid)}.json`,
      {
        method: 'POST',
        headers: {
          Authorization: getAuthHeader(cfg.accountSid, cfg.authToken),
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: params.toString(),
      }
    );
    return { ok: res.ok, status: res.status };
  };

  // Try idiomatic 'canceled' for pre-answer ringing calls; fall back to 'completed'
  const first = await tryUpdate('canceled');
  if (first.ok) return first;
  return tryUpdate('completed');
}

function escapeXml(str) {
  return String(str || '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&apos;');
}

function voiceForLanguage(lang = 'en') {
  if (lang === 'te') {
    return {
      language: 'te-IN',
      voice: 'Google.te-IN-Standard-A',
      speechLang: 'te-IN',
      silencePrompt: 'క్షమించండి, మీ మాట వినిపించలేదు. దయచేసి మళ్ళీ చెప్పండి.',
    };
  }
  if (lang === 'hi') {
    return {
      language: 'hi-IN',
      voice: 'Google.hi-IN-Wavenet-E',
      speechLang: 'hi-IN',
      silencePrompt: 'माफ़ कीजिए, आपकी आवाज़ सुनाई नहीं दी। कृपया फिर से बोलिए।',
    };
  }
  return {
    language: 'en-IN',
    voice: 'Polly.Kajal-Neural',
    speechLang: 'en-IN',
    silencePrompt: 'Sorry, I missed that — could you please say that once more?',
  };
}

function sayTag(text, lang = 'en') {
  const v = voiceForLanguage(lang);
  return `<Say voice="${v.voice}" language="${v.language}">${escapeXml(text)}</Say>`;
}

function twimlResponse(innerXml) {
  return `<?xml version="1.0" encoding="UTF-8"?>\n<Response>\n${innerXml}\n</Response>`;
}

/**
 * Builds a conversational speech <Gather> block (no keypad prompts; supports barge-in by voice).
 */
function gatherTwiml({
  actionUrl,
  promptText,
  lang = 'en',
  input = 'speech',
  timeout = 6,
  speechTimeout = 'auto',
  hints = '',
  fallbackText = null,
}) {
  const v = voiceForLanguage(lang);
  const attrs = [
    `input="${escapeXml(input)}"`,
    `language="${v.speechLang}"`,
    `speechModel="phone_call"`,
    `enhanced="true"`,
    `timeout="${timeout}"`,
    `action="${escapeXml(actionUrl)}"`,
    `method="POST"`,
  ];
  if (input.includes('speech') && speechTimeout) {
    attrs.push(`speechTimeout="${escapeXml(speechTimeout)}"`);
  }
  if (hints) attrs.push(`hints="${escapeXml(hints)}"`);

  const sep = actionUrl.includes('?') ? '&' : '?';
  const timeoutUrl = `${actionUrl}${sep}timeout=1`;
  const effectiveFallback = fallbackText || v.silencePrompt;

  return twimlResponse(
    `  <Gather ${attrs.join(' ')}>\n    ${sayTag(promptText, lang)}\n  </Gather>\n  ${sayTag(effectiveFallback, lang)}\n  <Redirect method="POST">${escapeXml(timeoutUrl)}</Redirect>`
  );
}

function hangupTwiml(promptText, lang = 'en') {
  return twimlResponse(`  ${sayTag(promptText, lang)}\n  <Hangup/>`);
}

function sendTwiml(res, xml) {
  res.setHeader('Content-Type', 'text/xml; charset=utf-8');
  return res.status(200).send(xml);
}

module.exports = {
  getTwilioConfig,
  createOutboundCall,
  cancelOrEndCall,
  escapeXml,
  sayTag,
  twimlResponse,
  gatherTwiml,
  hangupTwiml,
  sendTwiml,
};
