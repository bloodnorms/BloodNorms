// ============================================================================
// BloodNorms | api/_lib/ai-parser.js
// Deterministic + AI NLU parsers for noisy phone speech & natural WhatsApp text
// ============================================================================

const BLOOD_KEYPAD_MAP = {
  '1': 'O+',
  '2': 'O-',
  '3': 'A+',
  '4': 'A-',
  '5': 'B+',
  '6': 'B-',
  '7': 'AB+',
  '8': 'AB-',
};

/**
 * Extracts blood group from typed WhatsApp text, spoken phone speech, or keypad digit.
 */
function parseBloodGroup(raw, allowKeypad = false) {
  if (!raw) return null;
  const trimmed = String(raw).trim();
  if (allowKeypad && BLOOD_KEYPAD_MAP[trimmed]) {
    return BLOOD_KEYPAD_MAP[trimmed];
  }

  const n = trimmed
    .toLowerCase()
    .replace(/\boh\b/g, 'o')
    .replace(/\bbee?\b/g, 'b')
    .replace(/\beh\b|\bay\b/g, 'a')
    .replace(/\bplus\b|\bpos\b|\bpositive\b/g, '+')
    .replace(/\bminus\b|\bneg\b|\bnegative\b/g, '-')
    .replace(/[^a-z0-9+\-\s]/g, ' ')
    .replace(/\s+/g, '')
    .trim();

  const exact = [
    ['ab+', 'AB+'],
    ['ab-', 'AB-'],
    ['a+', 'A+'],
    ['a-', 'A-'],
    ['b+', 'B+'],
    ['b-', 'B-'],
    ['o+', 'O+'],
    ['o-', 'O-'],
  ];
  for (const [k, v] of exact) {
    if (n.includes(k)) return v;
  }
  return null;
}

/**
 * Parses role intent: 'need_blood' vs 'become_donor'.
 */
function parseRole(raw) {
  const s = String(raw || '').trim().toLowerCase();
  if (!s) return null;
  if (
    s === '2' ||
    s === 'btn_role_donor' ||
    /\b(become|register|join|volunteer|sign up|signup|want to be|like to be|donate blood)\b/.test(s) ||
    /^(donor|donate)$/i.test(s)
  ) {
    return 'become_donor';
  }
  if (
    s === '1' ||
    s === 'btn_role_need_blood' ||
    /\b(need|require|looking for|find|searching|urgent|emergency)\b.*\b(blood|unit|donor)\b|\bneed blood\b|\bblood needed\b|\bpatient\b/i.test(s)
  ) {
    return 'need_blood';
  }
  return null;
}

/**
 * Parses Yes / No confirmation across DTMF ('1'/'2'), English, Telugu, and Hindi.
 */
function parseYesNo(raw) {
  const original = String(raw || '').trim();
  const s = original.toLowerCase();
  if (!s) return null;
  if (
    s === '1' ||
    /^(yes|y|yeah|yup|sure|ok|okay|confirm|confirmed|agree|agreed|accept|healthy|none|eligible|avunu|ha|haan|han|haa)\b/i.test(s) ||
    /\b(yes|can donate|i can|am eligible|no problem|none apply|all clear|agree all|will come|will donate|i agree)\b/i.test(s) ||
    /^(हाँ|हां|जी हाँ|जी हां|जी|बिल्कुल|ठीक|ठीक है|स्वस्थ|तैयार)/.test(original) ||
    /(हाँ|हां|बिल्कुल|स्वस्थ हूँ|स्वस्थ हूं|दे सकता|दे सकती|तैयार हूँ|तैयार हूं)/.test(original) ||
    /^(అవును|సరే|ఓకే|తప్పకుండా|బాగున్నాను|వస్తాను)/.test(original) ||
    /(అవును|ఇవ్వగలను|సహాయం చేస్తాను|బాగానే ఉన్నాను)/.test(original)
  ) {
    return true;
  }
  if (
    s === '2' ||
    /^(no|n|nope|nah|cancel|decline|declined|not|busy|unavailable|ineligible|kadu|ledu|nahi|nahin)\b/i.test(s) ||
    /\b(not available|not eligible|cannot|can't|don't|have fever|yes apply|some apply)\b/i.test(s) ||
    /^(नहीं|नही|ना)/.test(original) ||
    /(नहीं आ सकता|नहीं दे सकता|नहीं कर सकता|व्यस्त हूँ|बुखार है)/.test(original) ||
    /^(కాదు|లేదు|లేను)/.test(original) ||
    /(రాలేను|ఇవ్వలేను|వీలు కాదు|కుదరదు)/.test(original)
  ) {
    return false;
  }
  return null;
}

const WORD_NUMS = {
  zero: 0, one: 1, two: 2, three: 3, four: 4, five: 5,
  six: 6, seven: 7, eight: 8, nine: 9, ten: 10,
  fifteen: 15, twenty: 20, twentyfive: 25, thirty: 30,
  forty: 40, fortyfive: 45, fifty: 50, sixty: 60,
  seventy: 70, eighty: 80, ninety: 90, hundred: 100,
};

function parseNumber(raw) {
  const s = String(raw || '').trim().toLowerCase();
  const digitMatch = s.match(/(\d+(?:\.\d+)?)/);
  if (digitMatch) return Number(digitMatch[1]);
  const compact = s.replace(/[\s\-]/g, '');
  if (WORD_NUMS[compact] !== undefined) return WORD_NUMS[compact];
  return null;
}

function parseGender(raw) {
  const s = String(raw || '').trim().toLowerCase();
  if (s === '1' || s === 'btn_gender_male' || /\b(male|man|boy|m)\b/.test(s)) return 'male';
  if (s === '2' || s === 'btn_gender_female' || /\b(female|woman|girl|lady|f)\b/.test(s)) return 'female';
  if (s === '3' || s === 'btn_gender_other' || /\b(other|non)\b/.test(s)) return 'other';
  return null;
}

function cleanSpokenName(raw) {
  return String(raw || '')
    .replace(/^(my name is|i am|this is|i'm|name is|it is)\s+/i, '')
    .replace(/[^a-zA-Z\s.]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function parseLanguageChoice(raw) {
  const s = String(raw || '').trim();
  if (!s) return null;
  if (/[\u0C00-\u0C7F]/.test(s) || /\b(telugu|telgu|telugulo|telugu\s*lo|teloogu)\b/i.test(s)) {
    return 'te';
  }
  if (/[\u0900-\u097F]/.test(s) || /\b(hindi|hindilo|hindi\s*lo|hindi\s*me|hindi\s*mein|hindustani|hinglish)\b/i.test(s)) {
    return 'hi';
  }
  if (/\b(english|inglish|eng)\b/i.test(s)) {
    return 'en';
  }
  return null;
}

/**
 * Calls OpenRouter (reasoning disabled for sub-second voice latency) with Gemini 3.8 Flash fallback.
 */
async function extractJsonWithAI(systemPrompt, userText) {
  const openrouterKey = (process.env.OPENROUTER_API_KEY || '').trim();
  const geminiKey = (process.env.GEMINI_API_KEY || '').trim();

  if (openrouterKey) {
    try {
      const model = (process.env.OPENROUTER_MODEL || '').trim() || 'nvidia/nemotron-3.5-lightning:free';
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 2800);
      const res = await fetch('https://openrouter.ai/api/v1/chat/completions', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${openrouterKey}`,
          'HTTP-Referer': 'https://bloodnorms.vercel.app',
          'X-Title': 'BloodNorms',
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          model,
          messages: [
            { role: 'system', content: `${systemPrompt} Return ONLY compact valid JSON.` },
            { role: 'user', content: userText },
          ],
          reasoning: { enabled: false },
          temperature: 0.2,
          max_tokens: 280,
        }),
        signal: controller.signal,
      });
      clearTimeout(timer);
      const data = await res.json();
      const raw = data?.choices?.[0]?.message?.content || '';
      const jsonMatch = raw.match(/\{[\s\S]*\}/);
      if (jsonMatch) return JSON.parse(jsonMatch[0]);
    } catch (_) {}
  }

  if (geminiKey) {
    try {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 2800);
      const res = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash:generateContent?key=${encodeURIComponent(geminiKey)}`,
        {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            contents: [{ parts: [{ text: `${systemPrompt}\nReturn ONLY valid JSON.\nInput: ${userText}` }] }],
            generationConfig: {
              temperature: 0.2,
              maxOutputTokens: 280,
              responseMimeType: 'application/json',
            },
          }),
          signal: controller.signal,
        }
      );
      clearTimeout(timer);
      const data = await res.json();
      const raw = data?.candidates?.[0]?.content?.parts?.[0]?.text || '';
      const jsonMatch = raw.match(/\{[\s\S]*\}/);
      if (jsonMatch) return JSON.parse(jsonMatch[0]);
    } catch (_) {}
  }

  return null;
}

module.exports = {
  BLOOD_KEYPAD_MAP,
  parseBloodGroup,
  parseRole,
  parseYesNo,
  parseNumber,
  parseGender,
  parseLanguageChoice,
  cleanSpokenName,
  extractJsonWithAI,
};
