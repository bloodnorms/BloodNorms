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
  en: 'natural, warm spoken Indian English (no markdown, no bullet points, conversational phone speech)',
  hi: 'natural, warm spoken Hindi in Devanagari script (हिंदी में स्वाभाविक बातचीत, आसान और विनम्र शब्द, कोई बुलेट पॉइंट नहीं)',
  te: 'natural, warm spoken Telugu in Telugu script (తెలుగులో సహజంగా, మర్యాదగా, స్పష్టమైన మాటల్లో మాట్లాడండి)',
};

const STATIC_COPY = {
  en: {
    askRole:
      "Thanks! I'll speak with you in English. Are you calling because a patient needs blood, or would you like to register as a volunteer blood donor?",
    askConsent:
      "I'd love to get you registered! Just quickly — donating through BloodNorms is completely free and voluntary, your phone number stays private until you accept a request, and you confirm you are between 18 and 65 years old and at least 45 kg. Is that okay with you to continue?",
    consentCancelled:
      "No problem at all. Whenever you feel ready in the future, just call us back or message Hi on WhatsApp. Take care!",
    askName: "Great! May I know your full name please?",
    askAge: (name) => `Nice speaking with you, ${name}. How old are you right now? Donors need to be between 18 and 65.`,
    ageIneligible: (name) =>
      `Thank you so much for wanting to help, ${name}. For your safety under national guidelines, donors must be aged 18 to 65. Take good care!`,
    askGender: 'Thank you. And what is your gender — male, female, or other?',
    askWeight: 'Got it. Roughly how much do you weigh in kilograms? The minimum required weight is 45 kg.',
    weightIneligible:
      'For your own safety, national guidelines require a minimum weight of 45 kg to donate blood. Thank you so much for stepping forward!',
    askBloodGroup: 'Which blood group do you have — for example O positive or B negative?',
    askPlatelets: (bg) =>
      `${bg} noted, thank you! Would you also be open to donating platelets if a critical dengue or cancer patient nearby needs them?`,
    askHealth1:
      'Now two quick health checks for safety. In the last few weeks, have you had any fever, cold, cough, jaundice, malaria, dengue, recent antibiotics, vaccination, or major dental work or surgery? If none of those apply, just say no or all clear.',
    askHealth2:
      'Thank you. Just five more quick checks — in the last 6 months have you had any tattoo or piercing, alcohol in the last 24 hours, pregnancy or breastfeeding, bleeding or heart issues, or travel to high-risk zones? Say no if none apply.',
    healthPauseNote:
      'Noted, thank you for being honest — we will keep your profile on a temporary safety pause so you stay safe.',
    askLocation:
      'Almost finished! Which city and neighborhood do you stay in, or you can tell me your 6-digit pincode?',
    locationUnclear:
      "Sorry, I couldn't quite place that location. Could you tell me your area and city name, or your 6-digit pincode?",
    askRadius: (area, city) =>
      `Wonderful, I've mapped ${area}, ${city}. Last question — around how many kilometers are you comfortable traveling to donate, like 5, 10, 25, or 50 kilometers?`,
    reqBloodGroup:
      "I'm right here to help. What blood group does the patient need?",
    reqUnits: (bg) =>
      `Got it, ${bg}. How many units of blood does the patient need right now?`,
    reqLocation: (units) =>
      `${units} unit noted. Which hospital and city or area is the patient in right now?`,
    reqLocationUnclear:
      "I didn't catch the exact hospital or city location. Could you tell me the hospital name along with the city or 6-digit pincode?",
    reqPatientName: (place) =>
      `Okay, I've located ${place}. What is the patient's first name so I can alert nearby blood banks and donors immediately?`,
    noInputBye:
      "I couldn't hear anyone on the line right now, so I'll hang up softly. Please call back or say Hi on WhatsApp anytime. Take care!",
    alreadyResponded: (name, channel) =>
      `Namaste ${name}. I'm calling from BloodNorms, and good news — we already received your reply ${channel === 'whatsapp' ? 'on WhatsApp' : 'earlier'}, so you don't need to do anything else on this call. Thank you so much!`,
    enoughDonors: (name) =>
      `Hello ${name}, this is Priya from BloodNorms. Good news — enough donors have already confirmed for this emergency request. Thank you so much for answering!`,
    noInputOfferEnd:
      "I couldn't catch your answer on the call, no worries at all — I've also left a message on your WhatsApp if you'd like to reply there. Take care!",
    offerIntro: ({ donorName, hospital, distKm, units, bloodGroup }) =>
      `Thank you for speaking with me, ${donorName}. There is an urgent patient at ${hospital}, about ${distKm} kilometers from you, needing ${units} unit of ${bloodGroup} blood right now. Could you possibly help and donate today?`,
    offerSafetyCheck: (donorName) =>
      `Thank you so much, ${donorName}! Just a quick check before I lock your Donor Pass — have you avoided donating blood in the last 3 months and are you feeling healthy with no fever or alcohol in the past 24 hours?`,
    offerDeclined: (donorName) =>
      `I completely understand, ${donorName}. Thanks for letting me know quickly — I've already updated your WhatsApp too so you won't get extra messages, and I'm reaching out to the next donor now. Take care!`,
    offerIneligible: (donorName) =>
      `Thank you for being careful and honest, ${donorName}. Your safety always comes first, so I won't book this pass today and I've updated your WhatsApp too. Take care!`,
    offerConfirmed: (donorName, spacedCode, hospital) =>
      `Wonderful news, ${donorName} — your Donor Pass is confirmed! Your 6-digit pass code for ${hospital} is ${spacedCode}. I have also sent the hospital location and family phone number to your WhatsApp right now. Thank you for saving a life!`,
  },
  hi: {
    askRole:
      'धन्यवाद! अब मैं आपसे हिंदी में बात करूंगी। बताइए, क्या किसी मरीज़ के लिए तुरंत खून की ज़रूरत है, या आप ब्लड डोनर के रूप में जुड़ना चाहते हैं?',
    askConsent:
      'बहुत बढ़िया, मैं अभी आपका नाम रजिस्टर कर देती हूँ। बस एक छोटी सी पुष्टि — BloodNorms पर रक्तदान पूरी तरह निःशुल्क है, आपका नंबर तब तक गोपनीय रहेगा जब तक आप खुद हाँ न कहें, और आपकी उम्र 18 से 65 साल व वजन कम से कम 45 किलो है। क्या हम आगे बढ़ें?',
    consentCancelled:
      'कोई बात नहीं जी। जब भी आप तैयार हों, दोबारा कॉल करें या व्हाट्सएप पर Hi लिखें। अपना ध्यान रखिए!',
    askName: 'जी बहुत अच्छे! कृपया अपना पूरा नाम बताइए?',
    askAge: (name) => `${name} जी, आपसे बात करके अच्छा लगा। आपकी उम्र अभी कितने साल है?`,
    ageIneligible: (name) =>
      `${name} जी, मदद करने के आपके जज़्बे के लिए धन्यवाद। स्वास्थ्य नियमों के अनुसार रक्तदान के लिए उम्र 18 से 65 साल के बीच होनी चाहिए। अपना ख्याल रखिए!`,
    askGender: 'ठीक है। आपका जेंडर क्या है — पुरुष, महिला या अन्य?',
    askWeight: 'समझ गई। आपका वजन लगभग कितने किलोग्राम है? रक्तदान के लिए कम से कम 45 किलो होना ज़रूरी है।',
    weightIneligible:
      'सुरक्षा के नियमों के अनुसार रक्तदान के लिए वजन कम से कम 45 किलोग्राम होना चाहिए। आगे आने के लिए आपका बहुत धन्यवाद!',
    askBloodGroup: 'आपका ब्लड ग्रुप कौन सा है, जैसे ओ पॉजिटिव या बी नेगेटिव?',
    askPlatelets: (bg) =>
      `${bg} नोट कर लिया, धन्यवाद! अगर किसी गंभीर मरीज़ को प्लेटलेट्स की ज़रूरत पड़े, तो क्या आप प्लेटलेट्स देने के लिए भी तैयार रहेंगे?`,
    askHealth1:
      'सुरक्षा के लिए दो छोटे स्वास्थ्य सवाल। क्या पिछले कुछ हफ्तों में आपको बुखार, सर्दी, खांसी, पीलिया, मलेरिया, डेंगू, कोई एंटीबायोटिक दवाई, टीकाकरण या बड़ा ऑपरेशन हुआ है? अगर इनमें से कुछ नहीं है, तो बस नहीं कहिए।',
    askHealth2:
      'धन्यवाद। बस आखिरी पाँच बातें — क्या पिछले 6 महीनों में टैटू बनवाया है, पिछले 24 घंटों में शराब ली है, या हृदय, रक्तस्राव या प्रेग्नेंसी से जुड़ी कोई स्थिति है? कुछ न होने पर नहीं बोल दीजिए।',
    healthPauseNote:
      'ईमानदारी से बताने के लिए धन्यवाद। आपकी सुरक्षा के लिए हम अभी आपकी प्रोफ़ाइल को अस्थायी विश्राम पर रख रहे हैं।',
    askLocation:
      'लगभग हो गया! आप किस शहर और इलाके में रहते हैं, या अपना 6 अंकों का पिनकोड बताइए?',
    locationUnclear:
      'माफ़ कीजिए, यह इलाका ठीक से नहीं मिल पाया। कृपया अपने शहर और इलाके का नाम या 6 अंकों का पिनकोड स्पष्ट बताइए।',
    askRadius: (area, city) =>
      `बहुत अच्छा, मैंने ${area}, ${city} सेव कर लिया है। आखिरी सवाल — ज़रूरत पड़ने पर आप कितने किलोमीटर तक जा सकते हैं, जैसे 5, 10, 25 या 50 किलोमीटर?`,
    reqBloodGroup:
      'चिंता मत कीजिए, मैं मदद के लिए हूँ। बताइए मरीज़ को किस ब्लड ग्रुप की ज़रूरत है?',
    reqUnits: (bg) =>
      `ठीक है, ${bg} समझ गई। अभी मरीज़ को कितने यूनिट खून चाहिए?`,
    reqLocation: (units) =>
      `${units} यूनिट नोट कर लिया। मरीज़ अभी किस अस्पताल में है और कौन सा शहर या इलाका है?`,
    reqLocationUnclear:
      'माफ़ कीजिए, अस्पताल या शहर की सही लोकेशन नहीं मिल पाई। कृपया अस्पताल के साथ शहर का नाम या पिनकोड बताइए।',
    reqPatientName: (place) =>
      `जी, मैंने ${place} देख लिया है। कृपया मरीज़ का पहला नाम बता दीजिए ताकि मैं अभी पास के ब्लड बैंकों और डोनर्स को कॉल भेज सकूँ?`,
    noInputBye:
      'माफ़ कीजिए, आपकी आवाज़ नहीं आ पा रही है। आप जब चाहें दोबारा कॉल कर सकते हैं या व्हाट्सएप पर Hi भेज सकते हैं। नमस्ते!',
    alreadyResponded: (name, channel) =>
      `नमस्ते ${name} जी। BloodNorms से प्रिया बोल रही हूँ — हमें आपका जवाब ${channel === 'whatsapp' ? 'व्हाट्सएप पर' : 'पहले ही'} मिल चुका है, इसलिए इस कॉल पर कुछ करने की ज़रूरत नहीं है। बहुत-बहुत धन्यवाद!`,
    enoughDonors: (name) =>
      `नमस्ते ${name} जी, प्रिया बोल रही हूँ। अच्छी खबर है — इस इमरजेंसी के लिए ज़रूरी डोनर पहले ही मिल चुके हैं। कॉल उठाने के लिए धन्यवाद!`,
    noInputOfferEnd:
      'कॉल पर आपकी आवाज़ ठीक से नहीं मिल पाई, कोई बात नहीं — मैंने व्हाट्सएप पर भी पूरी जानकारी भेज दी है। अपना ध्यान रखिए!',
    offerIntro: ({ donorName, hospital, distKm, units, bloodGroup }) =>
      `बात करने के लिए धन्यवाद, ${donorName} जी। आपसे लगभग ${distKm} किलोमीटर दूर ${hospital} में एक गंभीर मरीज़ को अभी ${units} यूनिट ${bloodGroup} खून की सख्त ज़रूरत है। क्या आप आज मदद करने आ सकते हैं?`,
    offerSafetyCheck: (donorName) =>
      `आपका दिल से शुक्रिया, ${donorName} जी! डोनर पास पक्का करने से पहले बस एक जांच — क्या पिछले 3 महीनों में आपने रक्तदान नहीं किया है और आज आप पूरी तरह स्वस्थ हैं, बिना बुखार या 24 घंटे में शराब के?`,
    offerDeclined: (donorName) =>
      `मैं पूरी तरह समझती हूँ ${donorName} जी। तुरंत बताने के लिए धन्यवाद — मैंने व्हाट्सएप भी अपडेट कर दिया है ताकि आपको दोबारा संदेश न आए। अब मैं दूसरे डोनर को कॉल कर रही हूँ। नमस्ते!`,
    offerIneligible: (donorName) =>
      `ईमानदारी से बताने के लिए धन्यवाद, ${donorName} जी। आपकी सुरक्षा सबसे पहले है, इसलिए मैं अभी पास जारी नहीं कर रही हूँ और व्हाट्सएप पर भी अपडेट कर दिया है। अपना ध्यान रखें!`,
    offerConfirmed: (donorName, spacedCode, hospital) =>
      `बधाई हो ${donorName} जी, आपका डोनर पास पक्का हो गया है! ${hospital} के लिए आपका पास कोड है ${spacedCode}। मैंने अस्पताल की लोकेशन और परिवार का नंबर अभी आपके व्हाट्सएप पर भेज दिया है। जीवन बचाने के लिए बहुत-बहुत धन्यवाद!`,
  },
  te: {
    askRole:
      'ధన్యవాదాలు! ఇక నుంచి నేను మీతో తెలుగులోనే మాట్లాడతాను. చెప్పండి — ఎవరికైనా అత్యవసరంగా రక్తం కావాలా, లేక మీరు వాలంటీర్ బ్లడ్ డోనర్‌గా పేరు నమోదు చేసుకోవాలనుకుంటున్నారా?',
    askConsent:
      'చాలా మంచిదండి, నేను మీ వివరాలను ఇప్పుడే రిజిస్టర్ చేస్తాను. ఒక చిన్న మాట — BloodNorms లో రక్తదానం పూర్తిగా ఉచితం, మీరు అంగీకరించే వరకు మీ నంబర్ రహస్యంగా ఉంటుంది, అలాగే మీ వయసు 18 నుండి 65 మధ్య ఉండి కనీసం 45 కిలోల బరువు ఉండాలి. మనం ముందుకు వెళ్ళవచ్చా?',
    consentCancelled:
      'పర్వాలేదండి. మీకు ఎప్పుడు వీలైతే అప్పుడు మళ్ళీ కాల్ చేయండి లేదా వాట్సాప్‌లో Hi అని పంపండి. జాగ్రత్తగా ఉండండి!',
    askName: 'సరే అండి! మీ పూర్తి పేరు చెప్పగలరా?',
    askAge: (name) => `${name} గారు, మీతో మాట్లాడటం చాలా సంతోషం. మీ వయసు ఎంత ఉంటుందండి?`,
    ageIneligible: (name) =>
      `మీరు సహాయం చేయాలని ముందుకు వచ్చినందుకు ధన్యవాదాలు ${name} గారు. ఆరోగ్య నియమాల ప్రకారం 18 నుండి 65 ఏళ్ళ లోపు వారే రక్తదానం చేయగలరు. జాగ్రత్తగా ఉండండి!`,
    askGender: 'ధన్యవాదాలు. మీ జెండర్ చెప్పగలరా — పురుషులా, మహిళా, లేక ఇతరులా?',
    askWeight: 'సరే అండి. మీ బరువు సుమారు ఎన్ని కిలోలు ఉంటుంది? రక్తదానానికి కనీసం 45 కిలోలు ఉండాలి.',
    weightIneligible:
      'మీ ఆరోగ్య భద్రత దృష్ట్యా కనీసం 45 కిలోల బరువు ఉండాలండి. ముందుకు వచ్చినందుకు మీకు చాలా ధన్యవాదాలు!',
    askBloodGroup: 'మీ బ్లడ్ గ్రూప్ ఏమిటండి? ఉదాహరణకు ఓ పాజిటివ్ లేదా బి నెగటివ్ లాగా చెప్పండి.',
    askPlatelets: (bg) =>
      `${bg} అని రాసుకున్నాను, ధన్యవాదాలు! ఎవరికైనా అత్యవసరంగా ప్లేట్‌లెట్స్ అవసరమైతే అవి కూడా ఇవ్వడానికి మీరు సిద్ధంగా ఉన్నారా?`,
    askHealth1:
      'భద్రత కోసం రెండు చిన్న ఆరోగ్య ప్రశ్నలు. గత కొన్ని వారాల్లో మీకు జ్వరం, జలుబు, దగ్గు, కామెర్లు, మలేరియా, డెంగ్యూ, యాంటీబయాటిక్స్, వ్యాక్సిన్ లేదా పెద్ద సర్జరీ లాంటివి ఏమైనా ఉన్నాయా? ఏమీ లేకపోతే లేవని చెప్పండి.',
    askHealth2:
      'ధన్యవాదాలు. చివరి ఐదు విషయాలు — గత 6 నెలల్లో టాటూ లేదా పియర్సింగ్ చేయించారా, గత 24 గంటల్లో మద్యం తీసుకున్నారా, లేదా గుండె, రక్తస్రావం, గర్భధారణ సంబంధిత విషయాలు ఏమైనా ఉన్నాయా? లేకపోతే లేవని చెప్పండి.',
    healthPauseNote:
      'నిజాయితీగా చెప్పినందుకు ధన్యవాదాలు. మీ ఆరోగ్య భద్రత కోసం ప్రస్తుతానికి మీ ప్రొఫైల్‌ను తాత్కాలికంగా విరామంలో ఉంచుతున్నాము.',
    askLocation:
      'దాదాపు పూర్తయిందండి! మీరు ఏ ఊరు, ఏ ఏరియాలో ఉంటారు, లేదా మీ 6 అంకెల పిన్‌కోడ్ చెప్పండి?',
    locationUnclear:
      'క్షమించండి, ఆ ప్రాంతం సరిగ్గా దొరకలేదు. దయచేసి మీ ఏరియా, పట్టణం పేరు లేదా 6 అంకెల పిన్‌కోడ్ స్పష్టంగా చెప్పండి.',
    askRadius: (area, city) =>
      `బాగుంది, ${area}, ${city} అని సేవ్ చేశాను. చివరి ప్రశ్న — అత్యవసర సమయంలో మీరు ఎన్ని కిలోమీటర్ల దూరం వరకు రాగలరు? 5, 10, 25, లేదా 50 కిలోమీటర్లా?`,
    reqBloodGroup:
      'కంగారు పడకండి, నేను సహాయం చేస్తాను. పేషెంట్‌కు ఏ బ్లడ్ గ్రూప్ అవసరం ఉందో చెప్పండి?',
    reqUnits: (bg) =>
      'సరే అండి, ' + bg + '. ప్రస్తుతం పేషెంట్‌కు ఎన్ని యూనిట్ల రక్తం అవసరం ఉంది?',
    reqLocation: (units) =>
      `${units} యూనిట్లు అని రాసుకున్నాను. ప్రస్తుతం పేషెంట్ ఏ హాస్పిటల్‌లో ఉన్నారు, ఏ ఊరు లేదా ఏరియా?`,
    reqLocationUnclear:
      'క్షమించండి, ఆ హాస్పిటల్ లేదా ఊరు వివరాలు స్పష్టంగా దొరకలేదు. దయచేసి హాస్పిటల్ పేరుతో పాటు పట్టణం లేదా పిన్‌కోడ్ చెప్పండి.',
    reqPatientName: (place) =>
      `సరే అండి, ${place} అని గుర్తించాను. వెంటనే సమీపంలోని బ్లడ్ బ్యాంకులకు మరియు డోనర్లకు సమాచారం పంపడానికి పేషెంట్ మొదటి పేరు చెప్పగలరా?`,
    noInputBye:
      'క్షమించండి, మీ మాటలు వినిపించడం లేదు. మీరు ఎప్పుడైనా మళ్ళీ కాల్ చేయవచ్చు లేదా వాట్సాప్‌లో Hi అని మెసేజ్ పంపవచ్చు. జాగ్రత్త అండి!',
    alreadyResponded: (name, channel) =>
      `నమస్కారం ${name} గారు. BloodNorms నుండి ప్రియ మాట్లాడుతున్నాను — ${channel === 'whatsapp' ? 'వాట్సాప్‌లో' : 'ఇంతకు ముందే'} మీ సమాధానం అందింది కాబట్టి ఈ కాల్‌లో మళ్ళీ ఏమీ చెప్పాల్సిన అవసరం లేదు. చాలా ధన్యవాదాలు!`,
    enoughDonors: (name) =>
      `నమస్కారం ${name} గారు, ప్రియ మాట్లాడుతున్నాను. శుభవార్త — ఈ అత్యవసర అవసరానికి తగినంత మంది డోనర్లు ఇప్పటికే దొరికారు. కాల్ ఎత్తినందుకు చాలా ధన్యవాదాలు!`,
    noInputOfferEnd:
      'ఈ కాల్‌లో మీ సమాధానం వినిపించలేదండి, పర్వాలేదు — మీ వాట్సాప్‌లో కూడా పూర్తి వివరాలు పంపాను, అక్కడ రిప్లై ఇవ్వవచ్చు. జాగ్రత్త!',
    offerIntro: ({ donorName, hospital, distKm, units, bloodGroup }) =>
      `మాట్లాడినందుకు ధన్యవాదాలు ${donorName} గారు. మీకు దాదాపు ${distKm} కిలోమీటర్ల దూరంలో ఉన్న ${hospital} లో ఒక అత్యవసర పేషెంట్‌కు ఇప్పుడు ${units} యూనిట్ల ${bloodGroup} రక్తం అవసరం ఉంది. మీరు ఈరోజు రక్తదానం చేసి సహాయం చేయగలరా?`,
    offerSafetyCheck: (donorName) =>
      `మీకు హృదయపూర్వక ధన్యవాదాలు ${donorName} గారు! మీ డోనర్ పాస్ కన్ఫర్మ్ చేసే ముందు ఒక్క చిన్న జాగ్రత్త — మీరు గత 3 నెలల్లో రక్తదానం చేయలేదు కదా, అలాగే ఈరోజు జ్వరం లేకుండా ఆరోగ్యంగా ఉన్నారా?`,
    offerDeclined: (donorName) =>
      `పూర్తిగా అర్థమైందండి ${donorName} గారు. వెంటనే చెప్పినందుకు ధన్యవాదాలు — మీరు మళ్ళీ ఇబ్బంది పడకుండా వాట్సాప్‌లో కూడా అప్‌డేట్ చేశాను. ఇప్పుడు మరో డోనర్‌కు కాల్ చేస్తున్నాము. జాగ్రత్తగా ఉండండి!`,
    offerIneligible: (donorName) =>
      `నిజాయితీగా చెప్పినందుకు ధన్యవాదాలు ${donorName} గారు. మీ ఆరోగ్యమే మాకు ముఖ్యం కాబట్టి ఇవాళ పాస్ ఇవ్వడం లేదు, వాట్సాప్‌లో కూడా అప్‌డేట్ చేశాను. జాగ్రత్తగా ఉండండి!`,
    offerConfirmed: (donorName, spacedCode, hospital) =>
      `చాలా సంతోషం ${donorName} గారు, మీ డోనర్ పాస్ కన్ఫర్మ్ అయింది! ${hospital} లో చూపించాల్సిన మీ పాస్ కోడ్ ${spacedCode}. హాస్పిటల్ అడ్రస్ మరియు కుటుంబ సభ్యుల నంబర్ ఇప్పుడే మీ వాట్సాప్‌కు పంపాను. ఒక ప్రాణం కాపాడుతున్నందుకు ధన్యవాదాలు!`,
  },
};

function getCopy(lang) {
  return STATIC_COPY[lang] || STATIC_COPY.en;
}

/**
 * Generates a warm, natural spoken reply AND extracts structured conversational fields
 * in English, Hindi, or Telugu using our OpenRouter / Gemini AI stack.
 */
async function converseVoiceTurn({
  mode,
  step,
  lang = 'en',
  userSpeech = '',
  slots = {},
  contextSummary = '',
  defaultReply = '',
}) {
  const cleanSpeech = String(userSpeech || '').trim();
  const detectedLang = parseLanguageChoice(cleanSpeech) || lang || 'en';
  const langRule = LANG_LABEL[detectedLang] || LANG_LABEL.en;

  const systemPrompt =
    `You are Priya, a real compassionate Indian emergency coordinator speaking live on a phone call for BloodNorms India. ` +
    `NEVER mention keypad buttons ("Press 1", "Press 2"), steps ("Step 3"), markdown, asterisks, or emojis. Speak briefly (1-2 warm human sentences max) in ${langRule}. ` +
    `Mode: ${mode}, Current focus: ${step}. Known data: ${JSON.stringify(slots)}. Extra context: ${contextSummary}. ` +
    `Analyze what the caller just said and extract ALL relevant info you hear even if they mentioned multiple details at once. ` +
    `Return JSON ONLY with keys: ` +
    `{"lang":"en|hi|te|null","intent":"accept|decline|question|unclear|null","role":"need_blood|become_donor|null","agree":true|false|null,` +
    `"full_name":string|null,"age":number|null,"gender":"male|female|other|null","weight_kg":number|null,` +
    `"blood_group":"O+|O-|A+|A-|B+|B-|AB+|AB-|null","platelets_ok":true|false|null,"health_clear":true|false|null,` +
    `"location_text":string|null,"travel_radius_km":number|null,"units":number|null,"hospital":string|null,"patient_name":string|null,` +
    `"reply":"natural spoken sentence in chosen language guiding the next thing needed (or answering their question)"}. Note: set health_clear=true if they say no/none/healthy to symptom questions, and health_clear=false ONLY if they actually report a health condition.`;

  const ai = cleanSpeech ? await extractJsonWithAI(systemPrompt, cleanSpeech) : null;
  return {
    ai,
    detectedLang: (ai?.lang && ['en', 'hi', 'te'].includes(ai.lang) ? ai.lang : detectedLang) || 'en',
    reply: (ai?.reply && String(ai.reply).trim()) || defaultReply,
  };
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
  localizeVoiceAnnouncement,
};
