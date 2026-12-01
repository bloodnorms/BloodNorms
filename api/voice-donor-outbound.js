// ============================================================================
// BloodNorms | api/voice-donor-outbound.js
// Twilio Outbound Donor Alert Call Handler:
// Plays request -> Captures confirmation & safety check -> Syncs WhatsApp immediately!
// ============================================================================

const { sbFetch, upsertVoiceCall } = require('./_lib/supabase');
const { parseYesNo } = require('./_lib/ai-parser');
const {
  getTwilioConfig,
  gatherTwiml,
  hangupTwiml,
  sendTwiml,
} = require('./_lib/twilio');
const { confirmContactByChannel } = require('./donor-dispatch');

function parseBody(req) {
  if (!req.body) return {};
  if (typeof req.body === 'string') {
    return Object.fromEntries(new URLSearchParams(req.body).entries());
  }
  return req.body;
}

module.exports = async (req, res) => {
  if (req.method !== 'POST' && req.method !== 'GET') {
    return res.status(405).send('Method Not Allowed');
  }

  const body = req.method === 'POST' ? parseBody(req) : req.query || {};
  const contactId = req.query?.contactId || body.contactId || '';
  const requestId = req.query?.requestId || body.requestId || '';
  const step = req.query?.step || 'offer';
  const event = req.query?.event || '';
  const retry = Number(req.query?.retry || 0);
  const callSid = body.CallSid || '';
  const twilioCfg = getTwilioConfig();

  // 1. Handle Twilio Call Status Callbacks (initiated, ringing, answered, completed, busy, no-answer)
  if (event === 'status') {
    const callStatus = body.CallStatus || 'completed';
    const duration = Number(body.CallDuration || body.Duration || 0);
    await upsertVoiceCall({
      callSid,
      phone: body.To || '+910000000000',
      direction: 'outbound',
      mode: 'ivr',
      durationSeconds: duration,
      outcome: callStatus,
      meta: { contact_id: contactId, request_id: requestId },
    }).catch(() => {});

    if (contactId && ['busy', 'no-answer', 'failed', 'canceled'].includes(callStatus)) {
      const cCheck = await sbFetch(
        `/rest/v1/request_contacts?id=eq.${encodeURIComponent(contactId)}&select=status&limit=1`
      );
      const currStatus = cCheck.ok && cCheck.data?.[0]?.status;
      if (['calling', 'contacting', 'queued'].includes(currStatus)) {
        await sbFetch(`/rest/v1/request_contacts?id=eq.${encodeURIComponent(contactId)}`, {
          method: 'PATCH',
          headers: { Prefer: 'return=minimal' },
          body: {
            channel_status_call: callStatus,
            updated_at: new Date().toISOString(),
          },
        }).catch(() => {});
      }
    }
    return res.status(200).json({ ok: true });
  }

  if (!contactId) {
    return sendTwiml(res, hangupTwiml('Thank you for answering BloodNorms. Goodbye.'));
  }

  // 2. Load current contact + request + donor state from Supabase
  const cRes = await sbFetch(
    `/rest/v1/request_contacts?id=eq.${encodeURIComponent(contactId)}&select=*,requests(*),donors(id,first_name,full_name,blood_group,phone)&limit=1`
  );
  if (!cRes.ok || !Array.isArray(cRes.data) || cRes.data.length === 0) {
    return sendTwiml(res, hangupTwiml('Thank you for answering BloodNorms. Take care.'));
  }

  const contact = cRes.data[0];
  const reqRow = contact.requests || {};
  const donor = contact.donors || {};
  const donorName = donor.first_name || donor.full_name || 'Hero';
  const bloodGroup = reqRow.blood_group || 'blood';
  const hospital = reqRow.hospital_name || reqRow.hospital_area || 'a nearby hospital';
  const distKm = Number(contact.distance_km ?? contact.ring_km ?? 1.0).toFixed(1);
  const units = reqRow.units_needed || 1;
  const resolvedRequestId = requestId || contact.request_id;
  const baseUrl = `${twilioCfg.baseUrl}/api/voice-donor-outbound?contactId=${encodeURIComponent(contact.id)}&requestId=${encodeURIComponent(resolvedRequestId)}`;

  // Guard 1: Donor already replied on WhatsApp moments ago!
  if (['accepted', 'declined', 'ineligible', 'on_the_way', 'arrived', 'donated'].includes(contact.status)) {
    const channelNote = contact.confirmed_channel === 'whatsapp' ? 'on WhatsApp' : 'earlier';
    return sendTwiml(
      res,
      hangupTwiml(
        `Namaste ${donorName}. We already received your response ${channelNote} for this BloodNorms emergency request, so no further action is needed on this call. Thank you!`
      )
    );
  }

  // Guard 2: Request is already closed or has enough donors
  if (['enough_donors', 'fulfilled', 'cancelled', 'expired'].includes(reqRow.status)) {
    return sendTwiml(
      res,
      hangupTwiml(
        `Hello ${donorName} from BloodNorms. Good news, enough donors have already confirmed for this emergency request. Thank you for picking up!`
      )
    );
  }

  const rawInput = (body.Digits || body.SpeechResult || '').trim();
  const isTimeout = req.query?.timeout === '1' && !rawInput;

  if (isTimeout && retry >= 1) {
    await sbFetch(`/rest/v1/request_contacts?id=eq.${encodeURIComponent(contact.id)}`, {
      method: 'PATCH',
      headers: { Prefer: 'return=minimal' },
      body: { channel_status_call: 'no_input_on_call', updated_at: new Date().toISOString() },
    }).catch(() => {});
    return sendTwiml(
      res,
      hangupTwiml('We did not receive a selection on this call. You can also respond directly on our WhatsApp message anytime. Take care!')
    );
  }

  // 3. Step 1 — Initial Offer Prompt or Process Offer Response
  if (step === 'offer') {
    if (!rawInput) {
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${baseUrl}&step=offer`,
          promptText:
            `Namaste ${donorName}. Urgent emergency blood request from BloodNorms. A critical patient at ${hospital}, ${distKm} kilometers away, urgently needs ${units} unit of ${bloodGroup} blood. Press 1 or say Yes if you can donate today. Press 2 or say No if you are not available.`,
          numDigits: 1,
          timeout: 8,
          hints: 'yes, i can donate, confirm, no, not available',
        })
      );
    }

    const canDonate = parseYesNo(rawInput);
    if (canDonate === true) {
      return sendTwiml(
        res,
        gatherTwiml({
          actionUrl: `${baseUrl}&step=eligibility`,
          promptText:
            `Thank you ${donorName}! Please confirm one quick safety check: Have you NOT donated blood in the last 90 days, and are you feeling healthy today with no fever or alcohol in 24 hours? Press 1 or say Yes to confirm your Donor Pass, or Press 2 if not eligible today.`,
          numDigits: 1,
          timeout: 8,
          hints: 'yes, eligible, healthy, no, not eligible',
        })
      );
    }

    if (canDonate === false) {
      await confirmContactByChannel({
        contactId: contact.id,
        requestId: resolvedRequestId,
        decision: 'declined',
        channel: 'voice',
      });
      return sendTwiml(
        res,
        hangupTwiml(
          `Thank you for letting us know, ${donorName}. We have also updated your WhatsApp so you do not need to reply again, and we are alerting another nearby donor. Take care!`
        )
      );
    }

    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${baseUrl}&step=offer&retry=${retry + 1}`,
        promptText: `Sorry, I did not catch that. Press 1 or say Yes if you can donate ${bloodGroup} blood at ${hospital}, or Press 2 if unavailable.`,
        numDigits: 1,
        timeout: 7,
      })
    );
  }

  // 4. Step 2 — Clinical Eligibility Confirmation -> Confirm & Sync WhatsApp!
  if (step === 'eligibility') {
    const eligible = parseYesNo(rawInput);

    if (eligible === true) {
      const confirmed = await confirmContactByChannel({
        contactId: contact.id,
        requestId: resolvedRequestId,
        decision: 'accepted',
        channel: 'voice',
        answers: {
          channel: 'voice',
          ninety_days_clear: true,
          healthy_today: true,
        },
      });

      const spokenCode = String(confirmed.code || '').split('').join(' ');
      return sendTwiml(
        res,
        hangupTwiml(
          `Wonderful! Your Donor Pass is confirmed for ${hospital}. Your 6 digit verification code is ${spokenCode}. We have sent a thank you confirmation and hospital directions to your WhatsApp right now, so you do not need to reply on WhatsApp again. Thank you for saving a life!`
        )
      );
    }

    if (eligible === false) {
      await confirmContactByChannel({
        contactId: contact.id,
        requestId: resolvedRequestId,
        decision: 'ineligible',
        channel: 'voice',
      });
      return sendTwiml(
        res,
        hangupTwiml(
          `Thank you for putting patient safety first, ${donorName}. We have updated your WhatsApp so no further reply is needed. Take care!`
        )
      );
    }

    return sendTwiml(
      res,
      gatherTwiml({
        actionUrl: `${baseUrl}&step=eligibility&retry=${retry + 1}`,
        promptText: 'Press 1 or say Yes to confirm you feel healthy and have not donated in 90 days, or Press 2 if not eligible today.',
        numDigits: 1,
        timeout: 7,
      })
    );
  }

  return sendTwiml(res, hangupTwiml('Thank you for answering BloodNorms. Goodbye.'));
};
