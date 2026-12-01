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
    .replace(/పాజిటివ్|पॉजिटिव|पॉज़िटिव/g, '+')
    .replace(/నెగటివ్|నెగెటివ్|नेगेटिव/g, '-')
    .replace(/\bఓ\b|ओ(?=\s*[+-])/g, 'o')
    .replace(/\bబీ?\b|बी(?=\s*[+-])/g, 'b')
    .replace(/\bఏబీ\b|एबी/g, 'ab')
    .replace(/\bఏ\b|ए(?=\s*[+-])/g, 'a')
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
  const original = String(raw || '').trim();
  const s = original.toLowerCase();
  if (!s) return null;
  if (
    s === '2' ||
    s === 'btn_role_donor' ||
    /\b(become|register|join|volunteer|sign up|signup|want to be|like to be|donate blood)\b/.test(s) ||
    /^(donor|donate)$/i.test(s) ||
    /(డోనర్|రక్తదాన|దాత|నమోదు|రిజిస్టర్|చేరాలనుకుంటున్నా|डोनर|रक्तदान|रजिस्टर|जुड़ना|दान करना)/.test(original)
  ) {
    return 'become_donor';
  }
  if (
    s === '1' ||
    s === 'btn_role_need_blood' ||
    /\b(need|require|looking for|find|searching|urgent|emergency)\b.*\b(blood|unit|donor)\b|\bneed blood\b|\bblood needed\b|\bpatient\b/i.test(s) ||
    /(రక్తం కావాలి|బ్లడ్ కావాలి|పేషెంట్|అత్యవసర|డోనర్ కావాలి|खून चाहिए|ब्लड चाहिए|रक्त चाहिए|मरीज़|इमरजेंसी)/.test(original)
  ) {
    return 'need_blood';
  }
  return null;
}

/**
 * Parses Yes / No confirmation across DTMF ('1'/'2'), English, Telugu, and Hindi.
 * Avoids misclassifying uncertain phrases like "not sure" or "wait" as hard declines.
 */
function parseYesNo(raw) {
  const original = String(raw || '').trim();
  const s = original.toLowerCase();
  if (!s) return null;
  if (/\b(not sure|no idea|maybe|wait|hold on|which|where|how far)\b/i.test(s)) {
    return null;
  }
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
    /^(no|n|nope|nah|cancel|decline|declined|busy|unavailable|ineligible|kadu|ledu|nahi|nahin)\b/i.test(s) ||
    /\b(not available|not eligible|not possible|cannot|can't|don't|have fever|yes apply|some apply)\b/i.test(s) ||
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
  'ఒకటి': 1, 'ఒక': 1, 'రెండు': 2, 'మూడు': 3, 'నాలుగు': 4, 'ఐదు': 5,
  'ఆరు': 6, 'ఏడు': 7, 'ఎనిమిది': 8, 'తొమ్మిది': 9, 'పది': 10,
  'ఇరవై': 20, 'పాతిక': 25, 'ముప్పై': 30, 'నలభై': 40, 'యాభై': 50, 'అరవై': 60,
  'एक': 1, 'दो': 2, 'तीन': 3, 'चार': 4, 'पांच': 5, 'पाँच': 5,
  'छह': 6, 'सात': 7, 'आठ': 8, 'नौ': 9, 'दस': 10,
  'बीस': 20, 'पच्चीस': 25, 'तीस': 30, 'चालीस': 40, 'पचास': 50, 'साठ': 60,
};

function parseNumber(raw) {
  const s = String(raw || '').trim().toLowerCase();
  const digitMatch = s.match(/(\d+(?:\.\d+)?)/);
  if (digitMatch) return Number(digitMatch[1]);
  const compact = s.replace(/[\s\-]/g, '');
  if (WORD_NUMS[compact] !== undefined) return WORD_NUMS[compact];
  for (const [k, v] of Object.entries(WORD_NUMS)) {
    if (k.length >= 2 && s.includes(k)) return v;
  }
  return null;
}

function parseGender(raw) {
  const original = String(raw || '').trim();
  const s = original.toLowerCase();
  if (
    s === '1' ||
    s === 'btn_gender_male' ||
    /\b(male|man|boy|m)\b/.test(s) ||
    /(పురుష|అబ్బాయి|మగ|पुरुष|लड़का|आदमी|मेल)/.test(original)
  ) {
    return 'male';
  }
  if (
    s === '2' ||
    s === 'btn_gender_female' ||
    /\b(female|woman|girl|lady|f)\b/.test(s) ||
    /(స్త్రీ|మహిళ|అమ్మాయి|ఆడ|महिला|लड़की|औरत|फीमेल)/.test(original)
  ) {
    return 'female';
  }
  if (
    s === '3' ||
    s === 'btn_gender_other' ||
    /\b(other|non)\b/.test(s) ||
    /(ఇతర|अन्य)/.test(original)
  ) {
    return 'other';
  }
  return null;
}

function cleanSpokenName(raw) {
  return String(raw || '')
    .replace(/^(my name is|patient name is|the patient name is|his name is|her name is|for patient|i am|this is|i'm|name is|it is|నా పేరు|నేను|मेरा नाम|मैं|मरीज़ का नाम)\s+/iu, '')
    .replace(/[^\p{L}\p{M}\s.]/gu, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

/**
 * Returns true if a caller's spoken turn sounds like a question, correction, or condition
 * across English, Telugu, Hindi, and Romanized transliteration so Voice AI listens & answers directly.
 */
function isQuestionOrConditional(raw) {
  const s = String(raw || '').trim();
  if (!s) return false;
  if (s.includes('?')) return true;
  if (
    /\b(how|what|which|where|when|why|who|whose|can i|could|cost|free|pay|but|wait|actually|sorry|change|instead|correct|later|already|hospital|distance|far|time|if|before|after|not sure|maybe|ekkada|entha|eppudu|ela|enduku|cheppandi|dabbula|kahan|kaha|kitna|kitne|kab|kaise|kaun|kyun|kyu|batao|ruko|aagandi|matlab|paise)\b/i.test(s)
  ) {
    return true;
  }
  if (
    /(ఎక్కడ|ఎంత|ఎప్పుడు|ఎలా|ఎందుకు|ఏంటి|ఏ|కానీ|తర్వాత|ఆగండి|చెప్పండి|డబ్బులు|మార్చండి|कहाँ|कब|क्या|कैसे|कितना|कौन|क्यों|लेकिन|मगर|रुकिए|बताओ|मुफ्त|पैसा|बदलो)/.test(s)
  ) {
    return true;
  }
  return false;
}

function parseLanguageChoice(raw) {
  const s = String(raw || '').trim();
  if (!s) return null;
  if (/[\u0C00-\u0C7F]/.test(s) || /\b(telugu|telgu|talugu|telugulo|telugu\s*lo|teloogu|telegu)\b/i.test(s)) {
    return 'te';
  }
  if (/[\u0900-\u097F]/.test(s) || /\b(hindi|hindhi|hindilo|hindi\s*lo|hindi\s*me|hindi\s*mein|hindustani|hinglish)\b/i.test(s)) {
    return 'hi';
  }
  if (/\b(english|inglish|eng|angrezi|angreji)\b/i.test(s)) {
    return 'en';
  }
  return null;
}

/**
 * Calls ultra-fast gemini-3.5-flash-lite (~0.7s native JSON) with gemini-flash-lite-latest & OpenRouter fallbacks,
 * keeping voice turn latency crisp while reliably understanding caller intent and questions.
 */
async function extractJsonWithAI(systemPrompt, userText) {
  const geminiKey = (process.env.GEMINI_API_KEY || '').trim();
  const openrouterKey = (process.env.OPENROUTER_API_KEY || '').trim();

  if (geminiKey) {
    for (const [model, timeoutMs] of [
      ['gemini-3.5-flash-lite', 3800],
      ['gemini-flash-lite-latest', 4200],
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
              contents: [{ parts: [{ text: `${systemPrompt}\nReturn ONLY valid JSON.\nCaller input: ${userText}` }] }],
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
        if (res.ok) {
          const data = await res.json();
          const raw = data?.candidates?.[0]?.content?.parts?.[0]?.text || '';
          const jsonMatch = raw.match(/\{[\s\S]*\}/);
          if (jsonMatch) return JSON.parse(jsonMatch[0]);
        }
      } catch (_) {}
    }
  }

  if (openrouterKey) {
    try {
      const model = (process.env.OPENROUTER_MODEL || '').trim() || 'openai/gpt-4o-mini';
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 4500);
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
  isQuestionOrConditional,
  extractJsonWithAI,
};
