// ============================================================================
// BloodNorms | api/_lib/twilio.js
// Real Twilio Programmable Voice REST Client & TwiML Generator (Zero Mocks)
// ============================================================================

const crypto = require('crypto');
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
      voice: (process.env.TWILIO_VOICE_TE || '').trim() || 'Google.te-IN-Chirp3-HD-Aoede',
      speechLang: 'te-IN',
      silencePrompt: 'క్షమించండి, మీ మాట వినిపించలేదు. దయచేసి మళ్ళీ చెప్పండి.',
    };
  }
  if (lang === 'hi') {
    return {
      language: 'hi-IN',
      voice: (process.env.TWILIO_VOICE_HI || '').trim() || 'Google.hi-IN-Chirp3-HD-Kore',
      speechLang: 'hi-IN',
      silencePrompt: 'माफ़ कीजिए, आपकी आवाज़ सुनाई नहीं दी। कृपया फिर से बोलिए।',
    };
  }
  return {
    language: 'en-IN',
    voice: (process.env.TWILIO_VOICE_EN || '').trim() || 'Google.en-IN-Chirp3-HD-Aoede',
    speechLang: 'en-IN',
    silencePrompt: 'Sorry, I missed that — could you please say that once more?',
  };
}

function signTtsParams(text, lang) {
  const secret = (process.env.TWILIO_AUTH_TOKEN || process.env.SUPABASE_SERVICE_ROLE_KEY || 'bn_tts').trim();
  return crypto
    .createHmac('sha256', secret)
    .update(`${lang}|${text}`)
    .digest('hex')
    .slice(0, 16);
}

function verifyTtsSig(text, lang, sig) {
  if (!sig) return false;
  const expected = signTtsParams(text, lang);
  return crypto.timingSafeEqual(Buffer.from(expected), Buffer.from(String(sig).padEnd(expected.length).slice(0, expected.length))) &&
    sig.length === expected.length;
}

/**
 * Generates warm human studio WAV audio (PCM 24kHz -> RIFF/WAV) using Gemini native TTS (`Aoede`),
 * with warm in-memory container caching so repeated/prefetched phrases return in 0ms.
 */
const TTS_WAV_CACHE = globalThis.__bnTtsWavCache || (globalThis.__bnTtsWavCache = new Map());

async function synthesizeHumanSpeechWav(text, lang = 'en') {
  const geminiKey = (process.env.GEMINI_API_KEY || '').trim();
  const cleanText = String(text || '').trim();
  if (!geminiKey || !cleanText) return null;

  const cacheKey = `${lang}|${cleanText}`;
  if (TTS_WAV_CACHE.has(cacheKey)) {
    return TTS_WAV_CACHE.get(cacheKey);
  }

  const langHint =
    lang === 'te'
      ? 'Speak warmly, clearly, and naturally in conversational Indian Telugu like a caring human coordinator:'
      : lang === 'hi'
      ? 'Speak warmly, clearly, and naturally in conversational Indian Hindi like a caring human coordinator:'
      : 'Speak warmly, clearly, and naturally in conversational Indian English like a caring human coordinator:';

  for (const [model, timeoutMs] of [
    ['gemini-3.8-flash-lite-tts', 6500],
    ['gemini-2.5-flash-preview-tts', 6000],
  ]) {
    try {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), timeoutMs);
      const res = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${encodeURIComponent(geminiKey)}`,
        {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            contents: [{ parts: [{ text: `${langHint}\n${cleanText}` }] }],
            generationConfig: {
              responseModalities: ['AUDIO'],
              speechConfig: { voiceConfig: { prebuiltVoiceConfig: { voiceName: 'Aoede' } } },
            },
          }),
          signal: controller.signal,
        }
      );
      clearTimeout(timer);
      if (!res.ok) continue;
      const data = await res.json();
      const b64 = data?.candidates?.[0]?.content?.parts?.[0]?.inlineData?.data;
      if (!b64) continue;
      const pcm = Buffer.from(b64, 'base64');
      if (pcm.length < 1000) continue;

      const header = Buffer.alloc(44);
      header.write('RIFF', 0);
      header.writeUInt32LE(36 + pcm.length, 4);
      header.write('WAVE', 8);
      header.write('fmt ', 12);
      header.writeUInt32LE(16, 16);
      header.writeUInt16LE(1, 20);
      header.writeUInt16LE(1, 22);
      header.writeUInt32LE(24000, 24);
      header.writeUInt32LE(48000, 28);
      header.writeUInt16LE(2, 32);
      header.writeUInt16LE(16, 34);
      header.write('data', 36);
      header.writeUInt32LE(pcm.length, 40);
      const wav = Buffer.concat([header, pcm]);
      if (TTS_WAV_CACHE.size >= 80) {
        const oldestKey = TTS_WAV_CACHE.keys().next().value;
        if (oldestKey) TTS_WAV_CACHE.delete(oldestKey);
      }
      TTS_WAV_CACHE.set(cacheKey, wav);
      return wav;
    } catch (_) {}
  }
  return null;
}

function buildTtsUrl(text, lang = 'en') {
  const cfg = getTwilioConfig();
  const cleanText = String(text || '').trim();
  const sig = signTtsParams(cleanText, lang);
  return `${cfg.baseUrl}/api/voice-inbound?tts=1&lang=${encodeURIComponent(lang)}&t=${encodeURIComponent(cleanText)}&sig=${sig}`;
}

/**
 * Triggers non-blocking CDN edge + warm-container pre-generation of a prompt WAV
 * when `TWILIO_VOICE_MODE=gemini_wav` is enabled.
 */
function warmTts(text, lang = 'en') {
  const voiceMode = (process.env.TWILIO_VOICE_MODE || 'streaming').trim().toLowerCase();
  if (voiceMode !== 'gemini_wav') return;
  const geminiKey = (process.env.GEMINI_API_KEY || '').trim();
  const cleanText = String(text || '').trim();
  if (!geminiKey || !cleanText || cleanText.length > 450) return;
  const playUrl = buildTtsUrl(cleanText, lang);
  if (playUrl.length < 1900) {
    fetch(playUrl).catch(() => {});
  }
}

/**
 * Renders Twilio speech output:
 * - Default ('streaming'): Instant (<150ms) Twilio native Google Chirp3-HD neural streaming <Say>
 *   so there is zero multi-second dead-air delay between conversational turns.
 * - Opt-in ('gemini_wav'): Uses synchronous Gemini native TTS WAV <Play> via /api/voice-inbound?tts=1.
 */
function sayTag(text, lang = 'en') {
  const geminiKey = (process.env.GEMINI_API_KEY || '').trim();
  const voiceMode = (process.env.TWILIO_VOICE_MODE || 'streaming').trim().toLowerCase();
  const cleanText = String(text || '').trim();

  if (voiceMode === 'gemini_wav' && geminiKey && cleanText.length > 0 && cleanText.length <= 450) {
    const playUrl = buildTtsUrl(cleanText, lang);
    if (playUrl.length < 1900) {
      return `<Play>${escapeXml(playUrl)}</Play>`;
    }
  }

  const v = voiceForLanguage(lang);
  return `<Say voice="${v.voice}" language="${v.language}">${escapeXml(cleanText)}</Say>`;
}

function twimlResponse(innerXml) {
  return `<?xml version="1.0" encoding="UTF-8"?>\n<Response>\n${innerXml}\n</Response>`;
}

/**
 * Builds a conversational speech <Gather> block (no keypad prompts; supports voice barge-in).
 * Uses speechModel="default" and crisp 1s end-of-speech detection so replies trigger rapidly.
 */
function gatherTwiml({
  actionUrl,
  promptText,
  lang = 'en',
  input = 'speech',
  timeout = 5,
  speechTimeout = '1',
  hints = '',
  fallbackText = null,
}) {
  const v = voiceForLanguage(lang);
  const attrs = [
    `input="${escapeXml(input)}"`,
    `language="${v.speechLang}"`,
    `speechModel="default"`,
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
  buildTtsUrl,
  warmTts,
  verifyTtsSig,
  synthesizeHumanSpeechWav,
  twimlResponse,
  gatherTwiml,
  hangupTwiml,
  sendTwiml,
};
