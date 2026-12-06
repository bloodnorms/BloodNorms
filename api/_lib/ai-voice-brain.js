// ============================================================================
// BloodNorms | api/_lib/ai-voice-brain.js
// Real-Time Human-Like Multilingual Voice AI Brain (English, Hindi, Telugu)
// Uses OpenRouter / Gemini 3.8 Flash so calls feel like speaking to Priya,
// never robotic IVR keypad menus ("No Press 1 / Press 2").
// ============================================================================

const {
  parseLanguageChoice,
  extractJsonWithAI,
} = require('./ai-parser');

const LANG_LABEL = {
  en: 'warm, friendly, natural spoken Indian English (short caring phone sentences, zero markdown, zero emojis)',
  hi: 'warm, friendly, natural spoken Indian Hindi in Devanagari (छोटे और विनम्र वाक्य, कोई मार्कडाउन नहीं)',
  te: 'warm, friendly, natural spoken Telugu in Telugu script (సహజమైన, మర్యాదగా ఉండే చిన్న మాటలు, ఎలాంటి గుర్తులు లేకుండా)',
};

const STATIC_COPY = {
  en: {
    askRole:
      "Thanks! I'll speak with you in English. Are you calling because someone needs blood urgently, or would you like to register as a volunteer donor?",
    askConsent:
      "I'd love to register you! Briefly — BloodNorms is completely free and voluntary, your number stays private until you accept a request, and donors are 18 to 65 years old and at least 45 kg. Shall we go ahead?",
    consentCancelled:
      "No problem at all. Whenever you are ready in the future, just call us back or message Hi on WhatsApp. Take care!",
    askName: 'Great! May I know your full name please?',
    askAge: (name) => `Nice speaking with you, ${name}. How old are you right now?`,
    ageIneligible: (name) =>
      `Thank you so much for stepping forward, ${name}. Under safety guidelines, donors need to be aged 18 to 65. Take good care!`,
    askGender: 'Thank you. What is your gender — male, female, or other?',
    askWeight: 'Got it. Roughly how much do you weigh in kilograms?',
    weightIneligible:
      'For your own safety, donors need to weigh at least 45 kg. Thank you so much for wanting to help!',
    askBloodGroup: 'Which blood group do you have — for example O positive or B negative?',
    askPlatelets: (bg) =>
      `${bg} noted, thank you! Would you also be open to donating platelets if a critical dengue or cancer patient nearby needs them?`,
    askHealth: (gender) =>
      String(gender || '').toLowerCase() === 'female'
        ? 'Quick health check — today are you free from fever, cold, antibiotics, pregnancy or breastfeeding, surgery or tattoo in the last 6 months, and alcohol in the last 24 hours? Just say yes I am fit, or tell me if anything applies.'
        : 'Quick health check — today are you free from fever, cold, antibiotics, recent surgery or tattoo in the last 6 months, and alcohol in the last 24 hours? Just say yes I am fit, or tell me if anything applies.',
    healthPauseNote:
      'Noted, thank you for letting me know — we will keep your profile paused until you feel 100 percent well.',
    askLocation:
      'Almost finished! Which city and neighborhood do you stay in, or your 6-digit pincode?',
    locationUnclear:
      "Sorry, I didn't quite catch that place. Could you tell me your area and city name, or your 6-digit pincode?",
    askRadius: (area, city) =>
      `Wonderful, I mapped ${area}, ${city}. Last thing — how many kilometers can you travel to donate, like 5, 10, 25, or 50 kilometers?`,
    reqBloodGroup:
      "I'm right here to help. Which blood group does the patient need?",
    reqUnits: (bg) =>
      `Got it, ${bg}. How many units of blood does the patient need right now?`,
    reqLocation: (units) =>
      `${units} unit noted. Which hospital and city or area is the patient in right now?`,
    reqLocationUnclear:
      "I didn't catch the hospital or city clearly. Could you repeat the hospital name along with the city or pincode?",
    reqPatientName: (place) =>
      `Okay, I found ${place}. What is the patient's first name before we review and confirm?`,
    reqConfirmDispatch: (patientName, bg, units, hospital) =>
      `Before I alert real volunteer donors for ${patientName}, ${units} unit of ${bg} at ${hospital}: this sends live WhatsApp messages and automated phone calls immediately. If you are only testing or checking, please say Cancel or hang up now — misuse or false alerts can result in strict legal action under Indian rules and permanent blocking. Is this a genuine emergency? Say Yes confirm to proceed, or Cancel to stop.`,
    reqConfirmClarify: () =>
      `Please say clearly — say Yes confirm if this is a genuine emergency to alert real donors now, or say Cancel if you are only testing.`,
    reqCancelledTest:
      'Understood — I have cancelled this request and no volunteer donors were contacted. Please raise emergency alerts only for genuine patient needs. Take care!',
    noInputBye:
      "I couldn't hear anyone on the line right now. Please call back or say Hi on WhatsApp anytime. Take care!",
    alreadyResponded: (name, channel) =>
      `Namaste ${name}. This is Priya from BloodNorms — we already received your reply ${channel === 'whatsapp' ? 'on WhatsApp' : 'earlier'}, so nothing else is needed on this call. Thank you so much!`,
    enoughDonors: (name) =>
      `Hello ${name}, Priya from BloodNorms here. Good news — enough donors have already confirmed for this emergency. Thank you for picking up!`,
    noInputOfferEnd:
      "No problem if you are busy right now — I've left the details on your WhatsApp too in case you can reply there. Take care!",
    offerIntro: ({ donorName, hospital, distKm, units, bloodGroup }) =>
      `Hi ${donorName}, Priya from BloodNorms. A patient at ${hospital}, ${distKm} km away, urgently needs ${units} unit of ${bloodGroup} blood. Can you donate today?`,
    offerSafetyCheck: (donorName) =>
      `Thank you, ${donorName}! One last check — confirm you are healthy and ready to donate now by saying Yes I am fit.`,
    offerSafetyClarify: () =>
      `Just to confirm — are you feeling completely healthy and ready to donate right now? Please say Yes I am fit, or say I cannot donate.`,
    offerDeclined: (donorName) =>
      `Understood, ${donorName}. Thanks for letting me know — I have updated your WhatsApp too. Take care!`,
    offerIneligible: (donorName) =>
      `Thank you for telling me, ${donorName}. Your safety comes first, so I won't issue a pass today. Take care!`,
    offerConfirmed: (donorName, spacedCode, hospital) =>
      `Awesome, ${donorName} — your Donor Pass for ${hospital} is confirmed! Your code is ${spacedCode}, and details are on your WhatsApp. Thank you!`,
    offerPriorDonationCheck: (donorName, dateStr) =>
      `Thank you, ${donorName}. One quick check — our records show a prior donation confirmation on ${dateStr}, which requires a 3-month gap. Did you actually donate then, or was it tapped by mistake or testing?`,
    offerPriorCheckUnclear: (dateStr) =>
      `Please tell me clearly — did you donate blood on ${dateStr} by saying Yes I donated, or say No I didn't donate so we can proceed.`,
    offerPriorDonationWait: (donorName, dateStr, eligibleDate) =>
      `Thank you for confirming, ${donorName}. Since you donated on ${dateStr}, safety rules require waiting 3 months until ${eligibleDate}. Please rest well and stay healthy!`,
  },
  hi: {
    askRole:
      'धन्यवाद! अब मैं आपसे हिंदी में बात करूँगी। बताइए — क्या किसी मरीज़ के लिए तुरंत खून चाहिए, या आप ब्लड डोनर के रूप में जुड़ना चाहते हैं?',
    askConsent:
      'बहुत अच्छा, मैं अभी आपका नाम जोड़ देती हूँ। बस छोटी सी पुष्टि — ब्लडनॉर्म्स पर रक्तदान बिल्कुल मुफ़्त है, आपके हाँ कहने तक नंबर गोपनीय रहता है, और उम्र 18 से 65 साल व वजन कम से कम 45 किलो होना चाहिए। क्या हम शुरू करें?',
    consentCancelled:
      'कोई बात नहीं जी। जब भी आप तैयार हों, दोबारा कॉल करें या व्हाट्सएप पर हाय लिखें। अपना ध्यान रखें!',
    askName: 'जी बहुत बढ़िया! कृपया अपना पूरा नाम बताइए?',
    askAge: (name) => `${name} जी, आपसे बात करके अच्छा लगा। आपकी उम्र अभी कितने साल है?`,
    ageIneligible: (name) =>
      `${name} जी, मदद के लिए आगे आने पर धन्यवाद। सुरक्षा नियमों के अनुसार उम्र 18 से 65 साल होनी चाहिए। अपना ध्यान रखिए!`,
    askGender: 'ठीक है। आपका जेंडर क्या है — पुरुष, महिला या अन्य?',
    askWeight: 'समझ गई। आपका वजन लगभग कितने किलोग्राम है?',
    weightIneligible:
      'सुरक्षा के लिए वजन कम से कम 45 किलो होना ज़रूरी है। मदद के लिए आगे आने पर आपका बहुत धन्यवाद!',
    askBloodGroup: 'आपका ब्लड ग्रुप कौन सा है, जैसे ओ पॉजिटिव या बी नेगेटिव?',
    askPlatelets: (bg) =>
      `${bg} लिख लिया, धन्यवाद! अगर किसी गंभीर मरीज़ को प्लेटलेट्स की ज़रूरत हो, तो क्या आप प्लेटलेट्स देने के लिए भी तैयार रहेंगे?`,
    askHealth: (gender) =>
      String(gender || '').toLowerCase() === 'female'
        ? 'एक छोटा स्वास्थ्य सवाल — क्या आज आप बिल्कुल स्वस्थ हैं और बुखार, एंटीबायोटिक, प्रेग्नेंसी या स्तनपान, पिछले 6 महीने के टैटू या सर्जरी, और 24 घंटे में शराब से मुक्त हैं? तैयार होने पर बोलिए हाँ मैं स्वस्थ हूँ।'
        : 'एक छोटा स्वास्थ्य सवाल — क्या आज आप बिल्कुल स्वस्थ हैं और बुखार, सर्दी, एंटीबायोटिक, पिछले 6 महीने के टैटू या सर्जरी, और 24 घंटे में शराब से मुक्त हैं? तैयार होने पर बोलिए हाँ मैं स्वस्थ हूँ।',
    healthPauseNote:
      'ईमानदारी से बताने के लिए धन्यवाद। आपकी सुरक्षा के लिए हम अभी आपकी प्रोफ़ाइल को अस्थायी विराम पर रख रहे हैं।',
    askLocation:
      'बस आखिरी चरण! आप किस शहर और इलाके में रहते हैं, या 6 अंकों का पिनकोड बताइए?',
    locationUnclear:
      'माफ़ कीजिए, यह जगह साफ समझ नहीं आई। कृपया अपने शहर और इलाके का नाम या पिनकोड फिर से बताइए।',
    askRadius: (area, city) =>
      `बहुत बढ़िया, मैंने ${area}, ${city} सेव कर लिया है। आखिरी बात — ज़रूरत पर आप कितने किलोमीटर तक आ सकते हैं, जैसे 5, 10, 25 या 50 किलोमीटर?`,
    reqBloodGroup:
      'चिंता मत कीजिए, मैं मदद के लिए हूँ। बताइए मरीज़ को किस ब्लड ग्रुप की ज़रूरत है?',
    reqUnits: (bg) =>
      `जी, ${bg} समझ गई। अभी मरीज़ को कितने यूनिट खून चाहिए?`,
    reqLocation: (units) =>
      `${units} यूनिट लिख लिया। मरीज़ अभी किस अस्पताल में है और कौन सा शहर या इलाका है?`,
    reqLocationUnclear:
      'माफ़ कीजिए, अस्पताल या शहर की लोकेशन समझ नहीं आई। कृपया अस्पताल का नाम और शहर फिर से बताइए।',
    reqPatientName: (place) =>
      `जी, ${place} मिल गया। विवरण कन्फर्म करने के लिए कृपया मरीज़ का पहला नाम बता दीजिए?`,
    reqConfirmDispatch: (patientName, bg, units, hospital) =>
      `${hospital} में ${patientName} के लिए ${units} यूनिट ${bg} की असली डोनर कॉल भेजने से पहले अंतिम पुष्टि: इससे तुरंत लाइव व्हाट्सएप और फोन कॉल अलर्ट जाएँगे। अगर आप सिर्फ़ टेस्टिंग कर रहे हैं, तो कृपया अभी कैंसिल बोलें या कॉल काट दें — गलत या फर्जी इमरजेंसी अलर्ट पर भारतीय नियमों के तहत सख्त कानूनी कार्रवाई और नंबर ब्लॉक किया जा सकता है। क्या यह असली इमरजेंसी है? आगे बढ़ने के लिए हाँ कन्फर्म बोलें, या रोकने के लिए कैंसिल बोलें।`,
    reqConfirmClarify: () =>
      `कृपया साफ बताइए — असली डोनर्स को अलर्ट भेजने के लिए बोलिए हाँ कन्फर्म, या सिर्फ़ टेस्टिंग हो तो बोलिए कैंसिल।`,
    reqCancelledTest:
      'ठीक है — मैंने यह अनुरोध रद्द कर दिया है और किसी भी डोनर को कोई अलर्ट नहीं भेजा गया है। कृपया केवल असली मरीज़ की ज़रूरत पर ही अलर्ट भेजें। नमस्ते!',
    noInputBye:
      'माफ़ कीजिए, आपकी आवाज़ ठीक से नहीं आ पाई। जब चाहें दोबारा कॉल करें या व्हाट्सएप पर हाय लिखें। नमस्ते!',
    alreadyResponded: (name, channel) =>
      `नमस्ते ${name} जी। ब्लडनॉर्म्स से प्रिया बोल रही हूँ — हमें आपका जवाब ${channel === 'whatsapp' ? 'व्हाट्सएप पर' : 'पहले ही'} मिल चुका है, इसलिए अब कुछ करने की ज़रूरत नहीं। धन्यवाद!`,
    enoughDonors: (name) =>
      `नमस्ते ${name} जी, प्रिया बोल रही हूँ। अच्छी खबर है — इस इमरजेंसी के लिए ज़रूरी डोनर पहले ही मिल गए हैं। कॉल उठाने के लिए धन्यवाद!`,
    noInputOfferEnd:
      'कोई बात नहीं जी, शायद आप व्यस्त हैं — मैंने व्हाट्सएप पर भी पूरी जानकारी भेज दी है। अपना ध्यान रखिए!',
    offerIntro: ({ donorName, hospital, distKm, units, bloodGroup }) =>
      `नमस्ते ${donorName} जी, ब्लडनॉर्म्स से प्रिया बोल रही हूँ। ${distKm} किलोमीटर दूर ${hospital} में अभी ${units} यूनिट ${bloodGroup} खून की सख्त ज़रूरत है। क्या आप आज मदद कर सकते हैं?`,
    offerSafetyCheck: (donorName) =>
      `शुक्रिया ${donorName} जी! आखिरी पुष्टि — अगर आप आज पूरी तरह स्वस्थ हैं और अभी रक्तदान कर सकते हैं, तो बोलिए हाँ मैं तैयार हूँ।`,
    offerSafetyClarify: () =>
      `बस एक बात पक्की कर रही हूँ — क्या आप बिल्कुल स्वस्थ हैं और अभी रक्तदान कर सकते हैं? कृपया बोलिए हाँ मैं तैयार हूँ, या मैं नहीं आ सकता।`,
    offerDeclined: (donorName) =>
      `मैं समझती हूँ ${donorName} जी। बताने के लिए धन्यवाद — मैंने व्हाट्सएप भी अपडेट कर दिया है। नमस्ते!`,
    offerIneligible: (donorName) =>
      `ईमानदारी के लिए धन्यवाद ${donorName} जी। आपकी सेहत सबसे पहले है, इसलिए अभी पास नहीं बना रही। अपना ध्यान रखें!`,
    offerConfirmed: (donorName, spacedCode, hospital) =>
      `बधाई हो ${donorName} जी, ${hospital} के लिए आपका डोनर पास पक्का हो गया है! आपका कोड ${spacedCode} है और लोकेशन व्हाट्सएप पर भेज दी है। धन्यवाद!`,
    offerPriorDonationCheck: (donorName, dateStr) =>
      `शुक्रिया ${donorName} जी। हमारे रिकॉर्ड में ${dateStr} को आपका पिछला रक्तदान कन्फर्म दिख रहा है, जिसके बाद 3 महीने का अंतर ज़रूरी होता है। क्या आपने सच में तब रक्तदान किया था, या गलती से या टेस्ट के लिए क्लिक हो गया था?`,
    offerPriorCheckUnclear: (dateStr) =>
      `कृपया साफ बताइए — अगर आपने ${dateStr} को रक्तदान किया था तो बोलिए हाँ किया था, या बोलिए नहीं किया था ताकि मैं आगे बढ़ सकूँ।`,
    offerPriorDonationWait: (donorName, dateStr, eligibleDate) =>
      `कन्फर्म करने के लिए धन्यवाद ${donorName} जी। ${dateStr} को रक्तदान के बाद 3 महीने यानी ${eligibleDate} तक आराम करना ज़रूरी है। अपना ध्यान रखिए!`,
  },
  te: {
    askRole:
      'ధన్యవాదాలు! ఇక నేను మీతో తెలుగులో మాట్లాడతాను. చెప్పండి — ఎవరికైనా అత్యవసరంగా రక్తం కావాలా, లేక మీరు డోనర్‌గా పేరు నమోదు చేసుకోవాలనుకుంటున్నారా?',
    askConsent:
      'చాలా మంచిదండి, ఇప్పుడే నమోదు చేస్తాను. బ్లడ్‌నార్మ్స్‌లో రక్తదానం పూర్తిగా ఉచితం, మీరు ఒప్పుకునే వరకు నంబర్ బయటకు వెళ్ళదు, అలాగే వయసు 18 నుండి 65, బరువు కనీసం 45 కిలోలు ఉండాలి. మనం ముందుకు వెళ్ళవచ్చా?',
    consentCancelled:
      'పర్వాలేదండి. మీకు ఎప్పుడు వీలైతే అప్పుడు మళ్ళీ కాల్ చేయండి లేదా వాట్సాప్‌లో హాయ్ అని పంపండి. జాగ్రత్త!',
    askName: 'సరే అండి! మీ పూర్తి పేరు చెప్పగలరా?',
    askAge: (name) => `${name} గారు, మీతో మాట్లాడటం సంతోషం. మీ వయసు ఎంత ఉంటుందండి?`,
    ageIneligible: (name) =>
      `సహాయం చేయాలని ముందుకు వచ్చినందుకు ధన్యవాదాలు ${name} గారు. నియమాల ప్రకారం 18 నుండి 65 ఏళ్ళ లోపు వారే రక్తదానం చేయగలరు. జాగ్రత్త అండి!`,
    askGender: 'సరే అండి. మీ జెండర్ చెప్పండి — పురుషులా, మహిళా, లేక ఇతరులా?',
    askWeight: 'అర్థమైంది. మీ బరువు సుమారు ఎన్ని కిలోలు ఉంటుంది?',
    weightIneligible:
      'మీ ఆరోగ్యం కోసం కనీసం 45 కిలోల బరువు ఉండాలి. సహాయం చేయాలని వచ్చినందుకు చాలా ధన్యవాదాలు!',
    askBloodGroup: 'మీ బ్లడ్ గ్రూప్ ఏమిటండి? ఉదాహరణకు ఓ పాజిటివ్ లేదా బి నెగటివ్.',
    askPlatelets: (bg) =>
      `${bg} రాసుకున్నాను అండి! ఎవరికైనా ప్లేట్‌లెట్స్ అవసరమైతే అవి కూడా ఇవ్వడానికి మీరు సిద్ధమా?`,
    askHealth: (gender) =>
      String(gender || '').toLowerCase() === 'female'
        ? 'ఒక్క చిన్న ఆరోగ్య ప్రశ్న — ఈరోజు మీరు జ్వరం, యాంటీబయాటిక్స్, గర్భధారణ లేదా పాలిచ్చే దశ, గత 6 నెలల సర్జరీ లేదా టాటూ, మరియు గత 24 గంటల్లో మద్యం లేకుండా పూర్తిగా ఆరోగ్యంగా ఉన్నారా? ఉంటే అవును ఫిట్‌గా ఉన్నాను అని చెప్పండి.'
        : 'ఒక్క చిన్న ఆరోగ్య ప్రశ్న — ఈరోజు మీరు జ్వరం, జలుబు, యాంటీబయాటిక్స్, గత 6 నెలల్లో సర్జరీ లేదా టాటూ, మరియు గత 24 గంటల్లో మద్యం లేకుండా పూర్తిగా ఆరోగ్యంగా ఉన్నారా? సిద్ధంగా ఉంటే అవును ఫిట్‌గా ఉన్నాను అని చెప్పండి.',
    healthPauseNote:
      'నిజాయితీగా చెప్పినందుకు ధన్యవాదాలు. మీ ఆరోగ్యం కోసం ప్రస్తుతానికి మీ ప్రొఫైల్‌ను విరామంలో ఉంచుతున్నాము.',
    askLocation:
      'దాదాపు పూర్తయింది అండి! మీరు ఏ ఊరు, ఏ ఏరియాలో ఉంటారు, లేదా మీ 6 అంకెల పిన్‌కోడ్ చెప్పండి?',
    locationUnclear:
      'క్షమించండి, ఆ ప్రాంతం సరిగ్గా దొరకలేదు. మీ ఏరియా మరియు పట్టణం పేరు లేదా పిన్‌కోడ్ మళ్ళీ చెప్పగలరా?',
    askRadius: (area, city) =>
      `బాగుంది, ${area}, ${city} సేవ్ చేశాను. చివరి ప్రశ్న — మీరు ఎన్ని కిలోమీటర్ల దూరం వరకు రాగలరు? 5, 10, 25, లేదా 50 కిలోమీటర్లా?`,
    reqBloodGroup:
      'కంగారు పడకండి, నేను సహాయం చేస్తాను. పేషెంట్‌కు ఏ బ్లడ్ గ్రూప్ అవసరం ఉంది?',
    reqUnits: (bg) =>
      `సరే అండి, ${bg}. ఇప్పుడు పేషెంట్‌కు ఎన్ని యూనిట్ల రక్తం కావాలి?`,
    reqLocation: (units) =>
      `${units} యూనిట్లు రాసుకున్నాను. పేషెంట్ ఏ హాస్పిటల్‌లో ఉన్నారు, ఏ ఊరు లేదా ఏరియా?`,
    reqLocationUnclear:
      'క్షమించండి, హాస్పిటల్ లేదా ఊరు స్పష్టంగా అర్థం కాలేదు. హాస్పిటల్ పేరుతో పాటు పట్టణం లేదా పిన్‌కోడ్ మళ్ళీ చెప్పండి.',
    reqPatientName: (place) =>
      `సరే అండి, ${place} గుర్తించాను. వివరాలు నిర్ధారించడానికి పేషెంట్ మొదటి పేరు చెప్పగలరా?`,
    reqConfirmDispatch: (patientName, bg, units, hospital) =>
      `${hospital} లో ${patientName} కోసం ${units} యూనిట్ల ${bg} నిజమైన డోనర్లకు అలర్ట్ పంపే ముందు చివరి నిర్ధారణ: దీనివల్ల వెంటనే లైవ్ వాట్సాప్ మెసేజ్‌లు మరియు ఫోన్ కాల్స్ వెళ్తాయి. మీరు కేవలం టెస్టింగ్ చేస్తుంటే దయచేసి ఇప్పుడే క్యాన్సిల్ చెప్పండి లేదా కాల్ కట్ చేయండి — తప్పుడు లేదా నకిలీ ఎమర్జెన్సీ అలర్ట్లపై భారత చట్టాల ప్రకారం కఠిన చర్యలు మరియు శాశ్వత బ్లాక్ ఉంటాయి. ఇది నిజమైన ఎమర్జెన్సీనా? పంపడానికి అవును కన్ఫర్మ్ చెప్పండి, లేదా ఆపడానికి క్యాన్సిల్ చెప్పండి.`,
    reqConfirmClarify: () =>
      `దయచేసి స్పష్టంగా చెప్పండి — నిజమైన ఎమర్జెన్సీ అయితే అవును కన్ఫర్మ్ అని, లేక టెస్టింగ్ అయితే క్యాన్సిల్ అని చెప్పండి.`,
    reqCancelledTest:
      'అర్థమైంది అండి — ఈ అభ్యర్థనను రద్దు చేశాను మరియు ఏ డోనర్‌కూ అలర్ట్ పంపలేదు. దయచేసి నిజమైన అత్యవసర పరిస్థితుల్లో మాత్రమే అలర్ట్ ఉపయోగించండి. జాగ్రత్త!',
    noInputBye:
      'క్షమించండి, మీ మాట వినిపించడం లేదు. ఎప్పుడైనా మళ్ళీ కాల్ చేయండి లేదా వాట్సాప్‌లో హాయ్ అని పంపండి. జాగ్రత్త!',
    alreadyResponded: (name, channel) =>
      `నమస్కారం ${name} గారు. బ్లడ్‌నార్మ్స్ నుండి ప్రియ మాట్లాడుతున్నాను — ${channel === 'whatsapp' ? 'వాట్సాప్‌లో' : 'ఇంతకు ముందే'} మీ సమాధానం అందింది కాబట్టి ఈ కాల్‌లో మళ్ళీ ఏమీ అవసరం లేదు. ధన్యవాదాలు!`,
    enoughDonors: (name) =>
      `నమస్కారం ${name} గారు, ప్రియ మాట్లాడుతున్నాను. శుభవార్త — ఈ పేషెంట్‌కు సరిపడా డోనర్లు ఇప్పటికే దొరికారు. కాల్ ఎత్తినందుకు ధన్యవాదాలు!`,
    noInputOfferEnd:
      'మీరు బిజీగా ఉన్నట్టున్నారు, పర్వాలేదండి — వాట్సాప్‌లో కూడా వివరాలు పంపాను. జాగ్రత్త!',
    offerIntro: ({ donorName, hospital, distKm, units, bloodGroup }) =>
      `నమస్కారం ${donorName} గారు, బ్లడ్‌నార్మ్స్ నుండి ప్రియ. ${distKm} కిలోమీటర్ల దూరంలో ఉన్న ${hospital} లో ఇప్పుడు ${units} యూనిట్ల ${bloodGroup} రక్తం అత్యవసరం. మీరు ఈరోజు సహాయం చేయగలరా?`,
    offerSafetyCheck: (donorName) =>
      `ధన్యవాదాలు ${donorName} గారు! చివరి మాట — మీరు ఈరోజు ఆరోగ్యంగా ఉండి రక్తదానం చేయడానికి సిద్ధంగా ఉంటే అవును నేను సిద్ధం అని చెప్పండి.`,
    offerSafetyClarify: () =>
      `ఒక్కసారి స్పష్టం చేయగలరా — మీరు ఆరోగ్యంగా ఉండి ఇప్పుడు రక్తదానం చేయగలరా? దయచేసి అవును నేను సిద్ధం లేదా నేను ఇవ్వలేను అని చెప్పండి.`,
    offerDeclined: (donorName) =>
      `అర్థమైందండి ${donorName} గారు. చెప్పినందుకు ధన్యవాదాలు — వాట్సాప్‌లో కూడా అప్‌డేట్ చేశాను. జాగ్రత్త!`,
    offerIneligible: (donorName) =>
      `నిజాయితీగా చెప్పినందుకు ధన్యవాదాలు ${donorName} గారు. మీ ఆరోగ్యమే ముఖ్యం కాబట్టి ఇవాళ పాస్ ఇవ్వడం లేదు. జాగ్రత్త!`,
    offerConfirmed: (donorName, spacedCode, hospital) =>
      `చాలా సంతోషం ${donorName} గారు, ${hospital} కోసం మీ డోనర్ పాస్ కన్ఫర్మ్ అయింది! మీ కోడ్ ${spacedCode}, వివరాలు వాట్సాప్‌లో పంపాను. ధన్యవాదాలు!`,
    offerPriorDonationCheck: (donorName, dateStr) =>
      `ధన్యవాదాలు ${donorName} గారు. ${dateStr} న మీరు రక్తదానం కన్ఫర్మ్ చేసినట్లు మా రికార్డులో ఉంది, నిబంధన ప్రకారం 3 నెలల గ్యాప్ ఉండాలి. మీరు నిజంగానే ఆరోజు రక్తదానం చేశారా, లేక పొరపాటున లేదా టెస్టింగ్ కోసం క్లిక్ చేశారా?`,
    offerPriorCheckUnclear: (dateStr) =>
      `దయచేసి స్పష్టంగా చెప్పండి — మీరు ${dateStr} న రక్తదానం చేశారా అవును చేశాను అని, లేక చేయలేదు అని చెప్పండి.`,
    offerPriorDonationWait: (donorName, dateStr, eligibleDate) =>
      `చెప్పినందుకు ధన్యవాదాలు ${donorName} గారు. ${dateStr} న రక్తదానం చేసినందున 3 నెలల తర్వాత ${eligibleDate} వరకు విశ్రాంతి తీసుకోండి. జాగ్రత్త అండి!`,
  },
};

function getCopy(lang) {
  return STATIC_COPY[lang] || STATIC_COPY.en;
}

/**
 * Generates a genuinely attentive, human-like spoken reply AND extracts structured conversational fields
 * in English, Hindi, or Telugu using recent call history so Priya actually listens, answers questions,
 * handles corrections, and keeps replies concise for fast voice TTS turnaround.
 */
async function converseVoiceTurn({
  mode,
  step,
  lang = 'en',
  userSpeech = '',
  slots = {},
  history = [],
  contextSummary = '',
  defaultReply = '',
}) {
  const cleanSpeech = String(userSpeech || '').trim();
  const detectedLang = parseLanguageChoice(cleanSpeech) || lang || 'en';
  const langRule = LANG_LABEL[detectedLang] || LANG_LABEL.en;
  const recentHistory = Array.isArray(history) && history.length > 0
    ? history.slice(-6).map((h) => `${h.role}: ${h.text}`).join(' | ')
    : 'none';

  const isOutbound = String(mode || '').startsWith('outbound_');
  const schemaLine = isOutbound
    ? `{"lang":"en|hi|te|null","intent":"accept|decline|question|unclear|null","health_clear":true|false|null,"direct_answer":string|null,"reply":"concise warm reply in caller language for current step ONLY"}`
    : `{"lang":"en|hi|te|null","intent":"accept|decline|question|unclear|null","role":"need_blood|become_donor|null","agree":true|false|null,"correction":true|false,` +
      `"full_name":string|null,"age":number|null,"gender":"male|female|other|null","weight_kg":number|null,` +
      `"blood_group":"O+|O-|A+|A-|B+|B-|AB+|AB-|null","platelets_ok":true|false|null,"health_clear":true|false|null,` +
      `"location_text":string|null,"travel_radius_km":number|null,"units":number|null,"hospital":string|null,"patient_name":string|null,` +
      `"direct_answer":string|null,"reply":"concise warm spoken reply addressing caller words and guiding ONLY the current step"}`;

  const systemPrompt = isOutbound
    ? `You are Priya, a caring Indian blood coordinator on an outbound emergency call. ` +
      `Rules: Reply warmly in ${langRule} in under 15 words (zero markdown/emojis). Answer any donor question directly in "direct_answer" (else null). ` +
      `NEVER ask registration fields (age/gender/weight/blood_group/city). Accept transliterated English ("ఎస్సై"/"ఎస్ ఐ కెన్ డొనేట్"/"यस" = accept). ` +
      `Set health_clear=true if fit/no fever/no issues, false ONLY on explicit illness/alcohol/refusal. ` +
      `Step: ${step} | Data: ${JSON.stringify(slots)} | Recent: ${recentHistory} | Context: ${contextSummary}\n` +
      `Return JSON ONLY: ${schemaLine}`
    : `You are Priya, a compassionate, attentive Indian emergency blood coordinator speaking live on a phone call for BloodNorms India. ` +
      `CRITICAL RULES:\n` +
      `1. LISTEN FIRST: Read the caller's words carefully, including phonetic Telugu/Hindi transliterations of English (e.g. "ఎస్సై"/"ఎస్ ఐ కెన్ డొనేట్"/"यस" = "Yes I can donate"). If they asked ANY question, expressed worry, corrected a detail, or gave a remark (e.g. "is it free?", "how far?", "which hospital?"), put a direct, warm 1-sentence answer (under 16 words) in "direct_answer". Set "direct_answer": null if they only answered without asking a question.\n` +
      `2. HANDLE CORRECTIONS: If the caller corrects a previously stored field, set "correction": true and extract the corrected field value.\n` +
      `3. NO 3-MONTH COOLDOWN: BloodNorms never blocks previously accepted/donated donors from helping on consecutive emergency requests.\n` +
      `4. GENDER HEALTH RULE: If gender is male or not female, NEVER mention pregnancy or breastfeeding.\n` +
      `5. BREVITY & NATURAL SPEECH: Speak briefly (1 short caring sentence under 16 words, zero markdown, zero emojis, zero "Press 1") in ${langRule}.\n` +
      `Mode: ${mode} | Current step: ${step} | Known data: ${JSON.stringify(slots)} | Recent turns: ${recentHistory} | Extra context: ${contextSummary}\n` +
      `Extract EVERY field spoken even if multiple appear together. Return JSON ONLY:\n${schemaLine}`;

  const ai = cleanSpeech ? await extractJsonWithAI(systemPrompt, cleanSpeech) : null;
  const cleanStr = (v) => (v && String(v).replace(/[*_`#]/g, '').trim()) || '';
  return {
    ai,
    detectedLang: (ai?.lang && ['en', 'hi', 'te'].includes(ai.lang) ? ai.lang : detectedLang) || 'en',
    directAnswer: cleanStr(ai?.direct_answer) || null,
    reply: cleanStr(ai?.reply) || defaultReply,
  };
}

/**
 * Combines Priya's direct answer to a caller's question with the exact next missing step prompt,
 * avoiding robotic repetition or stale prompts while staying concise for low-latency audio.
 */
function mergeAnswerAndNextPrompt(directAnswer, nextPrompt) {
  const ans = String(directAnswer || '').replace(/[*_`#]/g, '').trim();
  const next = String(nextPrompt || '').replace(/[*_`#]/g, '').trim();
  if (!ans) return next;
  if (!next) return ans;
  const norm = (s) => s.toLowerCase().replace(/[^\p{L}\p{N}]+/gu, ' ').trim();
  const normAns = norm(ans);
  const normNext = norm(next);
  if (!normAns) return next;
  if (normNext === normAns || normAns.includes(normNext)) return ans;
  if (normNext.includes(normAns)) return next;
  return `${ans} ${next}`;
}

/**
 * Translates any short English summary (e.g., bank search announcement / completion text)
 * smoothly into natural Hindi or Telugu speech when needed.
 */
async function localizeVoiceAnnouncement(englishText, lang = 'en') {
  if (!lang || lang === 'en') return englishText;
  const target = LANG_LABEL[lang] || LANG_LABEL.en;
  const ai = await extractJsonWithAI(
    `Translate this phone call message warmly into natural ${target}. Keep phone numbers, blood groups like O+, B-, and hospital names clear. Never use markdown or emojis. Return JSON {"reply": "..."}.`,
    englishText
  );
  return (ai?.reply && String(ai.reply).trim()) || englishText;
}

module.exports = {
  getCopy,
  converseVoiceTurn,
  mergeAnswerAndNextPrompt,
  localizeVoiceAnnouncement,
};
