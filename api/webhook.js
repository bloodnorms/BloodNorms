// ============================================================================
// BloodNorms | api/webhook.js
// Meta WhatsApp Cloud API Production Webhook Gateway
// ============================================================================

const crypto = require('crypto');
const { handleUserInteraction } = require('./ai-responder');
const { handleDonorResponse } = require('./donor-dispatch');
const { sendWhatsAppMessage } = require('./whatsapp-sender');
const {
  logMessageEvent,
  acquireMessageDedupLock,
  releaseMessageDedupLock,
} = require('./_lib/supabase');

function safeConstantEqual(a, b) {
  const bufA = Buffer.from(String(a || ''), 'utf8');
  const bufB = Buffer.from(String(b || ''), 'utf8');
  if (bufA.length === 0 || bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

module.exports = async (req, res) => {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Cache-Control', 'no-store');

  // 1. Meta Webhook Verification Handshake (GET)
  if (req.method === 'GET') {
    const mode = req.query['hub.mode'];
    const token = req.query['hub.verify_token'];
    const challenge = req.query['hub.challenge'];
    const configuredToken = (process.env.WHATSAPP_WEBHOOK_VERIFY_TOKEN || '').trim();

    const expectedToken = configuredToken || 'bloodnorms_wa_verify';
    const isTokenValid = safeConstantEqual(token, expectedToken);

    if (mode === 'subscribe' && isTokenValid) {
      return res.status(200).send(challenge);
    }
    return res.status(403).send('Forbidden: Invalid verify token');
  }

  // 2. Incoming Messages & Delivery Statuses from Meta WhatsApp (POST)
  if (req.method === 'POST') {
    try {
      const body = typeof req.body === 'string' ? JSON.parse(req.body || '{}') : req.body || {};
      const entry = body.entry?.[0];
      const changes = entry?.changes?.[0];
      const value = changes?.value;

      // Handle delivery status webhooks cleanly
      const statusEvent = value?.statuses?.[0];
      if (statusEvent && !value?.messages?.[0]) {
        await logMessageEvent({
          channel: 'whatsapp',
          direction: 'outbound',
          phone: statusEvent.recipient_id || '',
          eventType: 'delivery_status',
          status: statusEvent.status || 'unknown',
          payloadMeta: { message_id: statusEvent.id, errors: statusEvent.errors || null },
        }).catch(() => {});
        return res.status(200).json({ status: 'status_logged' });
      }

      const message = value?.messages?.[0];
      if (!message) {
        return res.status(200).json({ status: 'ignored_no_message' });
      }

      const from = message.from;
      const msgText =
        message.interactive?.button_reply?.title ||
        message.interactive?.list_reply?.title ||
        message.button?.text ||
        message.text?.body ||
        message.type;

      const isFirstDelivery = await acquireMessageDedupLock(message.id, from);
      if (!isFirstDelivery) {
        return res.status(200).json({ status: 'duplicate_ignored', messageId: message.id, from });
      }

      await logMessageEvent({
        channel: 'whatsapp',
        direction: 'inbound',
        phone: from,
        eventType: message.type || 'text',
        status: 'received',
        payloadMeta: { message_id: message.id, preview: String(msgText || '').slice(0, 40) },
      }).catch(() => {});

      // 1. Check if incoming reply is for an active Emergency Donor Alert
      const donorReply = await handleDonorResponse(from, message);
      if (donorReply) {
        const sendRes = await sendWhatsAppMessage(from, { ...donorReply, eventType: 'donor_response_ack' });
        if (sendRes && sendRes.ok === false && sendRes.errorCode !== 'not_configured') {
          await releaseMessageDedupLock(message.id);
        }
        return res.status(200).json({ status: 'donor_handled', from });
      }

      // 2. Route to Unified Role Selector / Blood Request / Donor Onboarding Engine
      const reply = await handleUserInteraction(message, from);
      const sendRes = await sendWhatsAppMessage(from, { ...reply, eventType: 'concierge_reply' });
      if (sendRes && sendRes.ok === false && sendRes.errorCode !== 'not_configured') {
        await releaseMessageDedupLock(message.id);
      }

      return res.status(200).json({ status: 'success', from });
    } catch (err) {
      const failedMsgId = req.body?.entry?.[0]?.changes?.[0]?.value?.messages?.[0]?.id;
      if (failedMsgId) {
        await releaseMessageDedupLock(failedMsgId).catch(() => {});
      }
      console.error('[WhatsApp Webhook] Error processing event:', err);
      if (!res.headersSent) {
        return res.status(200).json({ status: 'error_logged' });
      }
    }
    return;
  }

  return res.status(405).send('Method Not Allowed');
};
