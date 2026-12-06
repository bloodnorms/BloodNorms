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
const { parseRole, parseYesNo } = require('./_lib/ai-parser');
const {
  TRAVEL_OPTIONS,
  BLOOD_GROUPS: DONOR_BLOOD_GROUPS,
  ROLE_MENU_PAYLOAD,
  findDonorByPhone,
  buildExistingDonorMenuPayload,
  buildPauseLifeSaverHeading,
  updateDonorLocationById,
  updateDonorAttributesById,
  setDonorAwayStatus,
  startDonorRegistration,
  handleDonorRegistrationTurn,
} = require('./_lib/donor-registration');
const { recordFiveDayCheckinStamp } = require('./_lib/checkin-scheduler');
const { isColdOutreachEvent, handleColdOutreachTurn } = require('./_lib/cold-outreach');

const CANCEL_OR_TEST_RE =
  /\b(cancel|cancelled|stop|test|testing|tested|just\s+test|checking|just\s+checking|check|trial|trail|demo|mistake|prank|fake|wrong|sorry|abort|exit|back|don'?t\s+send|do\s+not\s+send|not\s+real|not\s+genuine|no\s+need|లేదు|వద్దు|కాదు|టెస్ట్|క్యాన్సిల్|రద్దు|నకిలీ|टెస్ट|कैंसिल|रद्द|नहीं|मत\s+भेजो|गलती)\b/i;

function hasCancelOrTestIntent(text, buttonId = '') {
  if (buttonId === 'btn_cancel_dispatch') return true;
  const trimmed = String(text || '').trim();
  if (!trimmed) return false;
  if (/^(no|n)$/i.test(trimmed)) return true;
  return CANCEL_OR_TEST_RE.test(trimmed);
}

function buildConfirmDispatchPayload(slots, details) {
  const bloodGroup = slots?.blood_group || 'O+';
  const units = Number(details?.units) || 1;
  const hospital = String(slots?.location?.name || 'Hospital').slice(0, 120);
  const patientName = String(details?.name || 'Patient').slice(0, 80);
  const age = Number(details?.age) || 35;

  const bodyText =
    `⚠️ *FINAL CONFIRMATION — LIVE DONOR ALERT* 🩸\n` +
    `━━━━━━━━━━━━━━━━━━━━\n` +
    `• 🩸 *Blood Group:* *${bloodGroup}* (${units} unit/s)\n` +
    `• 🏥 *Hospital:* ${hospital}\n` +
    `• 👤 *Patient:* ${patientName} (${age} yrs)\n\n` +
    `🚨 *REAL DONORS WILL BE CONTACTED NOW:*\n` +
    `Confirming will immediately trigger *live WhatsApp alerts & automated AI phone calls* to real volunteer donors nearby.\n\n` +
    `🛑 *TESTING OR CHECKING? PLEASE STOP NOW!*\n` +
    `BloodNorms is built strictly for *genuine medical emergencies*. Triggering fake or test alerts misuses life-saving emergency systems and can lead to *strict legal action & police/cyber-cell complaint under Indian Govt rules*, plus permanent blocking of your number.\n\n` +
    `Is this a *genuine patient emergency*?`;

  return {
    text: bodyText.length <= 1020 ? bodyText : `${bodyText.slice(0, 1017)}...`,
    buttons: [
      { id: 'btn_confirm_dispatch', title: '✅ Real Emergency' },
      { id: 'btn_edit_details', title: '✏️ Edit Details' },
      { id: 'btn_cancel_dispatch', title: '🛑 Stop / Testing' },
    ],
  };
}

async function executeAndFormatEmergencyDispatch({ phoneE164, sessionKey, slots, details }) {
  const { created, dispatch } = await createBloodRequest({
    phone: phoneE164,
    slots,
    details,
    origin: 'whatsapp',
  });

  if (!created) {
    const helpline = process.env.EMERGENCY_HELPLINE_PHONE || '+919849497911';
    return {
      text:
        `⚠️ *Temporary issue saving your emergency request.*\n` +
        `Your patient details & location are still saved — please tap *✅ Real Emergency* once more to retry, or call our *24x7 Emergency Helpline* immediately:\n` +
        `📞 *${helpline}*`,
      buttons: [
        { id: 'btn_confirm_dispatch', title: '✅ Real Emergency' },
        { id: 'btn_cancel_dispatch', title: '🛑 Stop / Testing' },
      ],
    };
  }

  const reqId = created.id;
  const contactedCount = dispatch?.totalContacted ?? 0;

  await saveSession({
    sessionKey,
    channel: 'whatsapp',
    phone: phoneE164,
    state: 'search_active',
    slots: { ...slots, request_id: reqId },
    requestId: created.id,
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
    buttons: [{ id: `btn_search_stop_${reqId}`, title: '🛑 Stop Searching' }],
  };
}

async function cancelPendingEmergencyRequest(phoneE164, sessionKey) {
  await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_role', slots: {} });
  return {
    text:
      `🛑 *Request Cancelled — Zero Donors Were Contacted* ✅\n━━━━━━━━━━━━━━━━━━━━\n` +
      `Thank you for stopping before live alerts were sent. No WhatsApp messages or AI calls were triggered to any volunteer donors.\n\n` +
      `⚠️ Please use emergency donor alerts *only* when a real patient genuinely needs blood.\n\n` +
      `Send *Hi* anytime to return to the main menu.`,
  };
}

async function renderMainMenuForPhone(phoneE164, sessionKey, options = {}) {
  const [existingDonor] = await Promise.all([
    findDonorByPhone(phoneE164),
    saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_role', slots: {} }),
    recordFiveDayCheckinStamp(phoneE164, 'inbound_hi'),
  ]);
  return existingDonor ? buildExistingDonorMenuPayload(existingDonor, options) : ROLE_MENU_PAYLOAD;
}

const BLOOD_GROUPS = DONOR_BLOOD_GROUPS;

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
  } else if (messageObj.type === 'button' && messageObj.button) {
    buttonId = messageObj.button.payload || '';
    text = messageObj.button.text || messageObj.button.payload || '';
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
  const session = await getSession(sessionKey);
  const state = session?.state || 'awaiting_role';
  const slots = { ...(session?.slots || {}) };

  // Global opt-out — EXCEPT when answering our final testing/stop confirmation warning,
  // where replying "STOP" should only cancel the pending alert without deactivating a registered donor.
  if (textUpper === 'STOP' || textUpper === 'ఆపండి' || textUpper === 'रोकें') {
    if (state === 'awaiting_confirm_dispatch') {
      return cancelPendingEmergencyRequest(phoneE164, sessionKey);
    }
    await Promise.all([
      saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'opted_out', slots: {} }),
      setDonorAwayStatus(phoneE164, true, 'whatsapp_stop'),
    ]);
    return {
      text:
        'BloodNorms: Emergency alerts & calls have been paused for your number under DPDP Act 2023.\n\nReply *START* or *Hi* anytime to resume. Take care!',
    };
  }

  // Pause / Resume donor alerts cleanly
  if (
    buttonId === 'btn_pause_alerts' ||
    /^(pause|pause\s+alerts|go\s+away|away|dnd|do\s+not\s+disturb)$/i.test(text)
  ) {
    const updatedDonor = await setDonorAwayStatus(phoneE164, true, 'donor_paused');
    if (updatedDonor) {
      await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_role', slots: {} });
      return buildExistingDonorMenuPayload(updatedDonor, {
        heading: buildPauseLifeSaverHeading(updatedDonor, { source: 'whatsapp' }),
      });
    }
  }

  if (
    buttonId === 'btn_resume_alerts' ||
    textUpper === 'START' ||
    /^(resume|resume\s+alerts|unpause|i'?m\s+back|available\s+again|active\s+again)$/i.test(text)
  ) {
    const updatedDonor = await setDonorAwayStatus(phoneE164, false, null);
    if (updatedDonor) {
      await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_role', slots: {} });
      return buildExistingDonorMenuPayload(updatedDonor, {
        heading: '▶️ *Welcome Back — Back On Duty to Save Lives!* ❤️🩸\nYou are active again for nearby emergency alerts.',
      });
    }
    return renderMainMenuForPhone(phoneE164, sessionKey);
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

  // Media guard: preserve active form/location progress if user sends a photo, voice note, document, or sticker
  const isUnsupportedMedia =
    !isLocation &&
    !text &&
    !buttonId &&
    Boolean(messageObj.type && !['text', 'interactive', 'location', 'button'].includes(messageObj.type));
  if (isUnsupportedMedia) {
    if (state === 'donor_update_location' || state.startsWith('donor_') || state.startsWith('awaiting_')) {
      return {
        text:
          `📎 We noticed a *${messageObj.type}* attachment, however I need a *text reply* or a *📍 Location Pin* (📎 → Location) for the current step.\n\nYour progress is saved — please send your reply, or type *Hi* to restart:`,
      };
    }
    return renderMainMenuForPhone(phoneE164, sessionKey);
  }

  // Direct edit-profile link trigger for bulk-imported / registered donors changing Name, Gender, Age, Weight, etc.
  if (
    !['awaiting_blood_group', 'awaiting_location', 'awaiting_choice', 'awaiting_details', 'awaiting_confirm_dispatch'].includes(state) &&
    /\b(edit|change|update|fix|wrong)\s+(my\s+)?(name|gender|age|weight|email|details|profile|info|information|record)\b/i.test(text)
  ) {
    const existingDonor = await findDonorByPhone(phoneE164);
    if (existingDonor) {
      return {
        text:
          `✏️ *Verify & Edit Your Full Donor Details* 🩸\n━━━━━━━━━━━━━━━━━━━━\n` +
          `To update your *Name, Blood Group, Gender, Age, Weight, Email, Location, or Radius*, open the secure verification page below:\n\n` +
          `👉 https://bloodnorms.vercel.app/#/donor/edit\n\n` +
          `1. Enter your mobile number and tap *Send WhatsApp OTP*\n` +
          `2. Enter the 6-digit code sent right here on WhatsApp\n` +
          `3. Save your changes — your refreshed card will appear automatically in this chat!`,
      };
    }
  }

  // Self-service corrections for bulk-imported donors ("change radius" / "change blood group")
  if (
    buttonId.startsWith('btn_fix_donor_radius_') ||
    /\b(change|update|edit|set)\s+(my\s+)?(travel\s+)?radius\b/i.test(text)
  ) {
    const existingDonor = await findDonorByPhone(phoneE164);
    if (existingDonor) {
      if (buttonId.startsWith('btn_fix_donor_radius_')) {
        const km = Number(buttonId.replace('btn_fix_donor_radius_', ''));
        const updatedDonor = await updateDonorAttributesById(existingDonor.id, { travel_radius_km: km }, existingDonor);
        await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_role', slots: {} });
        return buildExistingDonorMenuPayload(updatedDonor, {
          heading: `✅ *Travel radius updated to ${updatedDonor.travel_radius_km} KM!* 🚗`,
        });
      }
      return {
        text: `🚗 *Update Travel Radius*\nCurrent radius: *${existingDonor.travel_radius_km || 10} KM*\n\nSelect how far you can travel for emergencies:`,
        listTitle: 'Choose Radius',
        sectionTitle: 'Travel Distance',
        listItems: TRAVEL_OPTIONS.map((km) => ({
          id: `btn_fix_donor_radius_${km}`,
          title: `${km} KM`,
          description: `Alert me within ${km} km`,
        })),
      };
    }
  }

  if (
    buttonId.startsWith('btn_fix_donor_bg_') ||
    ((state === 'awaiting_role' || state === 'donor_completed') &&
      /\b(change|update|edit|fix|wrong)\s+(my\s+)?blood\s*group\b/i.test(text))
  ) {
    const existingDonor = await findDonorByPhone(phoneE164);
    if (existingDonor) {
      if (buttonId.startsWith('btn_fix_donor_bg_')) {
        const bg = buttonId.replace('btn_fix_donor_bg_', '');
        const updatedDonor = await updateDonorAttributesById(existingDonor.id, { blood_group: bg }, existingDonor);
        await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_role', slots: {} });
        return buildExistingDonorMenuPayload(updatedDonor, {
          heading: `✅ *Blood group updated to ${updatedDonor.blood_group}!* 🩸`,
        });
      }
      return {
        text: `🩸 *Correct Your Blood Group*\nCurrent saved blood group: *${existingDonor.blood_group || 'Not set'}*\n\nSelect your accurate blood group:`,
        listTitle: 'Select Blood Group',
        sectionTitle: 'Blood Groups',
        listItems: DONOR_BLOOD_GROUPS.map((g) => ({
          id: `btn_fix_donor_bg_${g}`,
          title: g,
          description: `Update donor blood group to ${g}`,
        })),
      };
    }
  }

  // Global Reset / Greeting ("Hi", "Hello", "Menu", "Start", "Profile") — anchored strictly so addresses like "Hi-Tech City" never reset mid-flow
  const isGreeting =
    /^(hi|hii+|hello|hey|namaste|నమస్కారం|menu|start|reset|my\s+profile|my\s+details|profile|details)[!.,?\s]*$/i.test(text) ||
    /^(hi|hello|hey|namaste)\s+(bloodnorms|team|sir|madam|there|priya)[!.,?\s]*$/i.test(text);
  if (isGreeting || (!session && !isLocation && !buttonId && !isColdOutreachEvent({ state, buttonId, text, messageObj }))) {
    return renderMainMenuForPhone(phoneE164, sessionKey);
  }

  // Isolated Cold-Outreach Verification Flow (runs before Need Blood location/group shortcuts so GPS pins & lists stay isolated)
  if (isColdOutreachEvent({ state, buttonId, text, messageObj })) {
    const coldReply = await handleColdOutreachTurn({
      sessionKey,
      phoneE164,
      state,
      slots,
      text,
      buttonId,
      messageObj,
    });
    if (coldReply) return coldReply;
  }

  // Change / Update Donor Location Trigger (button tap anytime, or text phrase only outside active Need Blood steps)
  const inNeedBloodStep = [
    'awaiting_blood_group',
    'awaiting_location',
    'awaiting_choice',
    'awaiting_details',
    'awaiting_confirm_dispatch',
  ].includes(state);
  if (
    buttonId === 'btn_change_location' ||
    (messageObj.type === 'button' && /^📍?\s*(change|update)\s+(my\s+)?location$/i.test(text)) ||
    (!inNeedBloodStep &&
      /\b(change|update|edit|modify|new|set)\s+(my\s+)?(donor\s+)?(location|address|city|area|pincode)\b/i.test(text))
  ) {
    const existingDonor = await findDonorByPhone(phoneE164);
    if (!existingDonor) {
      await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_role', slots: {} });
      return {
        text:
          `We couldn't find an existing donor profile for *${phoneE164}* yet.\n\n` +
          `Tap *Become a Donor* to register, or *Need Blood* for emergencies:`,
        buttons: ROLE_MENU_PAYLOAD.buttons,
      };
    }

    const locRow = existingDonor.donor_location_row || {};
    const savedLoc =
      [locRow.area || existingDonor.area, locRow.city || existingDonor.city]
        .filter((v, i, arr) => v && arr.indexOf(v) === i)
        .join(', ') || 'Not set yet';

    await saveSession({
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'donor_update_location',
      slots: { donor_id: existingDonor.id, role: 'change_location' },
    });

    return {
      text:
        `📍 *Update Your Donor Location*\n━━━━━━━━━━━━━━━━━━━━\n` +
        `👤 *Donor:* ${existingDonor.full_name || existingDonor.first_name || 'Registered Donor'} (*${existingDonor.blood_group || 'N/A'}*)\n` +
        `📌 *Current Location:* ${savedLoc}\n\n` +
        `Please share your *new location* now:\n` +
        `• Tap *📎 → Location* on WhatsApp to send your GPS pin, OR\n` +
        `• Type your *Area, City, or 6-digit Pincode* *(e.g. Madhapur, Hyderabad or 500081)*`,
      buttons: [{ id: 'btn_cancel_location', title: '❌ Cancel' }],
    };
  }

  // Role Choice: Need Blood (allowed from any idle/location-update state; stays isolated during registration fields)
  if (
    buttonId === 'btn_role_need_blood' ||
    ((!state.startsWith('donor_') || state === 'donor_update_location' || state === 'donor_completed') &&
      parseRole(buttonId || text) === 'need_blood')
  ) {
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

  // Donor Location Update Turn (runs BEFORE Need Blood location/pin handler so pins update donor profile!)
  if (state === 'donor_update_location') {
    if (buttonId === 'btn_cancel_location' || /^(cancel|back|exit|no)$/i.test(text)) {
      return renderMainMenuForPhone(phoneE164, sessionKey, {
        heading: '↩️ *Location update cancelled.* Here are your saved donor details:',
      });
    }

    const loc =
      isLocation || text.length >= 2
        ? await resolveLocation(messageObj.location, isLocation ? '' : text)
        : { resolved: false };

    if (!loc?.resolved || !Number.isFinite(Number(loc.lat)) || !Number.isFinite(Number(loc.lng))) {
      return {
        text:
          `I couldn't locate *"${text || 'that place'}"* accurately. 📍\n\n` +
          `Please share your *WhatsApp Location Pin* (📎 → Location) or type your *Area, City, or 6-digit Pincode*:`,
        buttons: [{ id: 'btn_cancel_location', title: '❌ Cancel' }],
      };
    }

    const existingDonor = await findDonorByPhone(phoneE164);
    if (!existingDonor) {
      return renderMainMenuForPhone(phoneE164, sessionKey);
    }

    const updatedDonor = await updateDonorLocationById(existingDonor.id, loc, existingDonor);
    await saveSession({
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'awaiting_role',
      slots: {},
    });

    return buildExistingDonorMenuPayload(updatedDonor, { updated: true });
  }

  // Role Switch / Donor Onboarding Flow (checks existing donor first so registered users never re-register)
  if (
    buttonId === 'btn_role_donor' ||
    ((state === 'awaiting_role' || state === 'donor_completed' || state === 'search_active' || state === 'search_completed') &&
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

  // If still awaiting_role/donor_completed (and didn't send location or blood group shortcut), show right menu
  const shortcutBg = buttonId.startsWith('btn_req_bg_')
    ? buttonId.replace('btn_req_bg_', '')
    : extractBloodGroup(text);

  if ((state === 'awaiting_role' || state === 'donor_completed') && !shortcutBg && !isLocation) {
    return renderMainMenuForPhone(phoneE164, sessionKey);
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

  if (
    /\b(change|update|edit|wrong)\s+(patient\s+|hospital\s+)?(location|hospital|city|area)\b/i.test(text) &&
    ['awaiting_choice', 'awaiting_details', 'awaiting_confirm_dispatch'].includes(state)
  ) {
    delete slots.location;
    await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_location', slots });
    return {
      text:
        `📍 Sure — let's update the *Patient Hospital / Area*:\n\n` +
        `Send a *WhatsApp Location Pin* (📎 → Location) or type the *Hospital, City, or 6-digit Pincode*:`,
    };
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

  // 5. Capture Patient Details -> Show Final Genuine-Emergency Confirmation Warning Gate BEFORE Alerting Donors
  if (state === 'awaiting_details') {
    if (
      buttonId === 'btn_cancel_dispatch' ||
      /^(cancel|stop|abort|exit|back|no|testing|test|just\s+testing|testing\s+only|test\s+only)[!.\s]*$/i.test(text)
    ) {
      return cancelPendingEmergencyRequest(phoneE164, sessionKey);
    }

    const details = await parsePatientDetails(text);
    const updatedSlots = { ...slots, details };
    await saveSession({
      sessionKey,
      channel: 'whatsapp',
      phone: phoneE164,
      state: 'awaiting_confirm_dispatch',
      slots: updatedSlots,
    });
    return buildConfirmDispatchPayload(updatedSlots, details);
  }

  // 6. Final Confirmation Gate -> Only Dispatch Live WhatsApp + AI Calls After Explicit Genuine Confirmation
  if (state === 'awaiting_confirm_dispatch') {
    if (
      buttonId === 'btn_edit_details' ||
      (!buttonId && /\b(edit|change|update|fix|wrong)\b/i.test(text) && !hasCancelOrTestIntent(text))
    ) {
      delete slots.details;
      await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_details', slots });
      return {
        text:
          `*Step 3 of 3 — Update Patient Details* 🚨\n━━━━━━━━━━━━━━━━━━━━\n` +
          `Near: *${slots.location?.name || 'Hospital'}*\n\n` +
          `Reply with updated patient details in one message:\n` +
          `• *Name, Age, Reason, Units*\n` +
          `*(Example: Ramesh, 45, Accident surgery, 2 units)*`,
      };
    }

    if (hasCancelOrTestIntent(text, buttonId)) {
      return cancelPendingEmergencyRequest(phoneE164, sessionKey);
    }

    const explicitConfirm =
      buttonId === 'btn_confirm_dispatch' ||
      parseYesNo(text) === true ||
      /\b(confirm|confirmed|genuine|real\s+emergency|real\s+need|send\s+alert|proceed|yes)\b/i.test(text);

    if (explicitConfirm && !hasCancelOrTestIntent(text, buttonId)) {
      if (!slots.location?.lat) {
        await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_location', slots });
        return {
          text: `📍 Your hospital location is missing. Please share your *WhatsApp Location Pin* or type *Hospital, City*:`,
        };
      }
      if (!slots.details) {
        await saveSession({ sessionKey, channel: 'whatsapp', phone: phoneE164, state: 'awaiting_details', slots });
        return {
          text: `Please send patient details once more (*Name, Age, Reason, Units*):`,
        };
      }
      return executeAndFormatEmergencyDispatch({
        phoneE164,
        sessionKey,
        slots,
        details: slots.details,
      });
    }

    // Ambiguous text while on confirmation step -> never auto-dispatch; re-display warning & buttons
    return buildConfirmDispatchPayload(slots, slots.details || {});
  }

  return renderMainMenuForPhone(phoneE164, sessionKey);
}

module.exports = { handleUserInteraction, ROLE_MENU_PAYLOAD };
