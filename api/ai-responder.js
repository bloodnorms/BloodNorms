// ============================================================================
// BloodNorms | api/ai-responder.js
// Unified WhatsApp Concierge:
// "Hi" -> Choose [Need Blood] or [Become a Donor] -> Full End-to-End Flows
// ============================================================================

const {
  extractBloodGroup,
  resolveLocation,
  formatLiveBanksReply,
  getSession,
  saveSession,
  createBloodRequest,
  stopSearch,
  resumeSearch,
  parsePatientDetails,
} = require('./emergency-concierge');
const { toE164 } = require('./_lib/phone');
const { parseRole } = require('./_lib/ai-parser');
const {
  startDonorRegistration,
  handleDonorRegistrationTurn,
} = require('./_lib/donor-registration');

const BLOOD_GROUPS = ['O+', 'O-', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-'];

const ROLE_MENU_PAYLOAD = {
  text:
    `Namaste! 🙏 Welcome to *BloodNorms* — Emergency Blood Network.\n━━━━━━━━━━━━━━━━━━━━\n` +
    `How can we help you today?\n\n` +
    `1️⃣ *Need Blood* — Find nearest blood banks & alert nearby donors via WhatsApp + Call\n` +
    `2️⃣ *Become a Donor* — Register your profile in 2 minutes to save lives nearby\n\n` +
    `📞 *24x7 Emergency Helpline:* ${process.env.EMERGENCY_HELPLINE_PHONE || '+919849497911'}\n\n` +
    `Tap a button below to begin:`,
  buttons: [
    { id: 'btn_role_need_blood', title: '🩸 Need Blood' },
    { id: 'btn_role_donor', title: '🤝 Become a Donor' },
  ],
};

function buildBloodGroupListPayload(prefixText) {
  return {
    text: prefixText,
    listTitle: 'Choose Blood Group',
    sectionTitle: 'Blood Groups',
    listItems: BLOOD_GROUPS.map((g) => ({
      id: `btn_req_bg_${g}`,
      title: g,
      description: `Request urgent ${g} blood`,
    })),
  };
}

function extractIncomingTextAndButton(messageObj) {
  let text = '';
  let buttonId = '';

  if (messageObj.type === 'interactive') {
    if (messageObj.interactive?.button_reply) {
      buttonId = messageObj.interactive.button_reply.id || '';
      text = messageObj.interactive.button_reply.title || '';
    } else if (messageObj.interactive?.list_reply) {
      buttonId = messageObj.interactive.list_reply.id || '';
      text = messageObj.interactive.list_reply.title || '';
    }
  } else if (typeof messageObj.text === 'string') {
    text = messageObj.text;
  } else if (messageObj.text?.body) {
    text = messageObj.text.body;
  }

  return { text: text.trim(), buttonId: buttonId.trim() };
}

async function handleUserInteraction(messageObj, fromPhone) {
  const phoneE164 = toE164(fromPhone);
  const sessionKey = `wa:${phoneE164}`;
  const isLocation = messageObj.type === 'location' || Boolean(messageObj.location);
  const { text, buttonId } = extractIncomingTextAndButton(messageObj);
  const textUpper = text.toUpperCase();

  // Global opt-out
  if (textUpper === 'STOP' || textUpper === 'ఆపండి' || textUpper === 'रोकें') {
    await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'opted_out', slots: {} });
    return { text: 'BloodNorms: You have been opted out.\n\nReply *Hi* or *START* anytime to resume. Take care!' };
  }

  // Requester Search Stop / Resume buttons
  if (buttonId.startsWith('btn_search_stop_') || /stop searching|keep stopped|found enough/i.test(textUpper)) {
    const reqId = buttonId.replace('btn_search_stop_', '');
    if (reqId) await stopSearch(reqId);
    await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'search_completed', slots: {}, requestId: reqId || null });
    return {
      text:
        `🛑 *Emergency Donor Search Stopped* ✅\n━━━━━━━━━━━━━━━━━━━━\n` +
        `We stopped alerting extra donors and cancelled pending calls.\n\n` +
        `Confirmed donors remain on your Live Radar:\n👉 https://bloodnorms.vercel.app/#/track/${reqId || 'live'}`,
      buttons: reqId ? [{ id: `btn_search_more_${reqId}`, title: '🔍 Search More' }] : undefined,
    };
  }

  if (buttonId.startsWith('btn_search_more_')) {
    const reqId = buttonId.replace('btn_search_more_', '');
    if (reqId) await resumeSearch(reqId);
    await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'search_active', slots: {}, requestId: reqId || null });
    return {
      text:
        `📡 *Emergency Donor Search Resumed!* 🩸\n━━━━━━━━━━━━━━━━━━━━\nExpanding radius to alert more donors by WhatsApp & Call.\n\n` +
        `👉 https://bloodnorms.vercel.app/#/track/${reqId || 'live'}`,
      buttons: [{ id: `btn_search_stop_${reqId}`, title: '🛑 Stop Searching' }],
    };
  }

  const session = await getSession(sessionKey);
  const state = session?.state || 'awaiting_role';
  const slots = { ...(session?.slots || {}) };

  // Global Reset / Greeting ("Hi", "Hello", "Menu", "Start")
  const isGreeting = /^(hi|hii+|hello|hey|namaste|నమస్కారం|menu|start|reset)\b/i.test(text);
  if (isGreeting || (!session && !isLocation && !buttonId)) {
    await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_role', slots: {} });
    return ROLE_MENU_PAYLOAD;
  }

  // Role Switch / Donor Onboarding Flow (only when choosing role, never hijack mid-form!)
  if (
    buttonId === 'btn_role_donor' ||
    ((state === 'awaiting_role' || state === 'search_active' || state === 'search_completed') &&
      parseRole(buttonId || text) === 'become_donor')
  ) {
    return startDonorRegistration({ sessionKey, channel: 'whatsapp', phone: phoneE164 });
  }

  if (state.startsWith('donor_') && state !== 'donor_completed') {
    return handleDonorRegistrationTurn({
      session,
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      text,
      buttonId,
      locationObj: messageObj.location,
    });
  }

  // Role Choice: Need Blood
  if (buttonId === 'btn_role_need_blood' || parseRole(buttonId || text) === 'need_blood') {
    await saveSession({
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'awaiting_blood_group',
      slots: { role: 'need_blood' },
    });
    return buildBloodGroupListPayload(
      `🩸 *Emergency Blood Request — Step 1 of 3*\n━━━━━━━━━━━━━━━━━━━━\nWhat *Blood Group* does the patient need?\n\nTap *Choose Blood Group* below or reply with the group (e.g. *O+*, *B+*):`
    );
  }

  // If still awaiting_role (and didn't send location or blood group shortcut), prompt role choice clearly
  const shortcutBg = buttonId.startsWith('btn_req_bg_')
    ? buttonId.replace('btn_req_bg_', '')
    : extractBloodGroup(text);

  if (state === 'awaiting_role' && !shortcutBg && !isLocation) {
    await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_role', slots: {} });
    return ROLE_MENU_PAYLOAD;
  }

  // --- NEED BLOOD FLOW ---

  // 1. GPS Location Pin sent mid-conversation
  if (isLocation) {
    const loc = await resolveLocation(messageObj.location, text);
    slots.location = loc;
    if (slots.blood_group) {
      await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_choice', slots });
      const banksText = await formatLiveBanksReply({
        lat: loc.lat,
        lng: loc.lng,
        locName: loc.name,
        bloodGroup: slots.blood_group,
      });
      return {
        text: banksText,
        buttons: [
          { id: 'btn_find_donors', title: '🚀 Alert Donors Now' },
          { id: 'btn_change_group', title: 'Change Blood Group' },
        ],
      };
    }
    await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_blood_group', slots });
    return buildBloodGroupListPayload(
      `📍 Location received: *${loc.name}* ✅\n\n*Step 1 of 3:* Select the required *Blood Group*:`
    );
  }

  if (buttonId === 'btn_change_group' || /change blood group/i.test(text)) {
    delete slots.blood_group;
    await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_blood_group', slots });
    return buildBloodGroupListPayload('Please choose the required *Blood Group*:');
  }

  // 2. Blood Group captured
  if (shortcutBg && (state === 'awaiting_blood_group' || state === 'awaiting_role' || state === 'awaiting_choice')) {
    slots.blood_group = shortcutBg;
    if (slots.location?.lat) {
      await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_choice', slots });
      const banksText = await formatLiveBanksReply({
        lat: slots.location.lat,
        lng: slots.location.lng,
        locName: slots.location.name,
        bloodGroup: shortcutBg,
      });
      return {
        text: banksText,
        buttons: [
          { id: 'btn_find_donors', title: '🚀 Alert Donors Now' },
          { id: 'btn_change_group', title: 'Change Blood Group' },
        ],
      };
    }
    await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_location', slots });
    return {
      text:
        `Got it — *${shortcutBg}* noted! 🩸\n\n` +
        `*Step 2 of 3 — Patient Hospital / Area:*\n` +
        `📍 Send your *Location Pin* (tap 📎 → Location)\n` +
        `or type your *Hospital, City, or 6-digit Pincode* *(e.g. Apollo Hospital Hyderabad or 500033)*.`,
    };
  }

  if (state === 'awaiting_blood_group') {
    return buildBloodGroupListPayload('Please select or type the required *Blood Group* (e.g. *O+*, *B+*, *AB-*):');
  }

  // 3. Hospital / Area Text Location Intake
  if (state === 'awaiting_location') {
    const loc = await resolveLocation(null, text);
    if (!loc.resolved || !loc.lat) {
      return {
        text:
          `I couldn't locate *"${text}"* accurately. 📍\n\n` +
          `Please send your *WhatsApp Location Pin* (📎 → Location) or type your *Hospital + City or 6-digit Pincode*:`,
      };
    }
    slots.location = loc;
    await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_choice', slots });
    const banksText = await formatLiveBanksReply({
      lat: loc.lat,
      lng: loc.lng,
      locName: loc.name,
      bloodGroup: slots.blood_group || 'O+',
    });
    return {
      text: banksText,
      buttons: [
        { id: 'btn_find_donors', title: '🚀 Alert Donors Now' },
        { id: 'btn_change_group', title: 'Change Blood Group' },
      ],
    };
  }

  // 4. Confirm Mobilizing Nearby Donors
  if (state === 'awaiting_choice') {
    if (
      buttonId === 'btn_find_donors' ||
      /find donors|alert donors|donor|search|yes|1|అవును|हाँ/i.test(textUpper)
    ) {
      await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_details', slots });
      return {
        text:
          `*Step 3 of 3 — Patient Details* 🚨\n━━━━━━━━━━━━━━━━━━━━\n` +
          `Near: *${slots.location?.name || 'Hospital'}*\n\n` +
          `Reply with patient details in one message:\n` +
          `• *Name, Age, Reason, Units*\n` +
          `*(Example: Ramesh, 45, Accident surgery, 2 units)*`,
      };
    }
    return {
      text: 'You can call any blood bank listed above, or tap below whenever you want us to call & message nearby volunteer donors:',
      buttons: [{ id: 'btn_find_donors', title: '🚀 Alert Donors Now' }],
    };
  }

  // 5. Create Real Request & Fire Instant WhatsApp + Twilio Voice Dispatch
  if (state === 'awaiting_details') {
    const details = await parsePatientDetails(text);
    const { created, dispatch } = await createBloodRequest({
      phone: phoneE164,
      slots,
      details,
      origin: 'whatsapp',
    });

    const reqId = created ? created.id : 'live-active';
    const contactedCount = dispatch?.totalContacted ?? 0;

    await saveSession({
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'search_active',
      slots: { ...slots, request_id: reqId },
      requestId: created ? created.id : null,
    });

    const statusHeader = contactedCount > 0
      ? `• 📲 *${contactedCount} nearby eligible donor(s)* alerted via **WhatsApp + Automated Phone Call**\n• 🔔 Instant alerts enabled on both channels`
      : `• 📡 *Live request posted* — no registered donors within 30 km of *${slots.location?.name}* right now\n• 🏥 Please call the blood banks listed above and share your Live Radar link with family/local groups`;

    return {
      text:
        `🚨 *EMERGENCY RADAR ACTIVATED!* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
        `• 🩸 *Blood Group:* *${slots.blood_group || 'O+'}* (${details.units} unit/s)\n` +
        `• 🏥 *Hospital:* ${slots.location?.name || 'Hospital'}\n` +
        `• 👤 *Patient:* ${details.name} (${details.age} yrs)\n\n` +
        `📡 *Live Status:*\n${statusHeader}\n\n` +
        `📱 *Live Radar & Donor Tracking:*\n👉 https://bloodnorms.vercel.app/#/track/${reqId}`,
      buttons: created ? [{ id: `btn_search_stop_${reqId}`, title: '🛑 Stop Searching' }] : undefined,
    };
  }

  return ROLE_MENU_PAYLOAD;
}

module.exports = { handleUserInteraction, ROLE_MENU_PAYLOAD };
