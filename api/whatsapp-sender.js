// ============================================================================
// BloodNorms | api/whatsapp-sender.js
// Outbound Meta WhatsApp Graph API Dispatcher (Buttons, Lists, Templates & Logs)
// ============================================================================

const fs = require('fs');
const path = require('path');
const { logMessageEvent } = require('./_lib/supabase');
const { toWhatsAppDigits } = require('./_lib/phone');

const GRAPH_VERSION = 'v19.0';

async function postToMeta(phoneId, token, body) {
  const res = await fetch(`https://graph.facebook.com/${GRAPH_VERSION}/${phoneId}/messages`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify(body),
  });
  const data = await res.json().catch(() => ({}));
  return { ok: res.ok, status: res.status, data };
}

function buildMetaPayload(toDigits, payload) {
  if (typeof payload === 'object' && payload.template?.name) {
    const components = [];
    if (payload.template.headerImage) {
      components.push({
        type: 'header',
        parameters: [{ type: 'image', image: payload.template.headerImage }],
      });
    } else if (payload.template.headerVideo) {
      components.push({
        type: 'header',
        parameters: [{ type: 'video', video: payload.template.headerVideo }],
      });
    }
    if (Array.isArray(payload.template.parameters) && payload.template.parameters.length > 0) {
      components.push({
        type: 'body',
        parameters: payload.template.parameters.map((p) => ({
          type: 'text',
          text: String(p),
        })),
      });
    }

    return {
      messaging_product: 'whatsapp',
      recipient_type: 'individual',
      to: toDigits,
      type: 'template',
      template: {
        name: payload.template.name,
        language: { code: payload.template.languageCode || 'en_US' },
        ...(components.length > 0 ? { components } : {}),
      },
    };
  }

  if (typeof payload === 'object' && payload.image && (payload.image.id || payload.image.link)) {
    return {
      messaging_product: 'whatsapp',
      recipient_type: 'individual',
      to: toDigits,
      type: 'image',
      image: {
        ...(payload.image.id ? { id: String(payload.image.id) } : { link: String(payload.image.link) }),
        ...(payload.caption ? { caption: String(payload.caption).substring(0, 1024) } : {}),
      },
    };
  }

  if (typeof payload === 'object' && payload.video && (payload.video.id || payload.video.link)) {
    return {
      messaging_product: 'whatsapp',
      recipient_type: 'individual',
      to: toDigits,
      type: 'video',
      video: {
        ...(payload.video.id ? { id: String(payload.video.id) } : { link: String(payload.video.link) }),
        ...(payload.caption ? { caption: String(payload.caption).substring(0, 1024) } : {}),
      },
    };
  }

  if (typeof payload === 'object' && Array.isArray(payload.listItems) && payload.listItems.length > 0) {
    return {
      messaging_product: 'whatsapp',
      recipient_type: 'individual',
      to: toDigits,
      type: 'interactive',
      interactive: {
        type: 'list',
        body: { text: payload.text },
        action: {
          button: (payload.listTitle || 'Select Option').substring(0, 20),
          sections: [
            {
              title: (payload.sectionTitle || 'Options').substring(0, 24),
              rows: payload.listItems.slice(0, 10).map((item) => ({
                id: String(item.id).substring(0, 200),
                title: String(item.title).substring(0, 24),
                ...(item.description
                  ? { description: String(item.description).substring(0, 72) }
                  : {}),
              })),
            },
          ],
        },
      },
    };
  }

  if (typeof payload === 'object' && Array.isArray(payload.buttons) && payload.buttons.length > 0) {
    return {
      messaging_product: 'whatsapp',
      recipient_type: 'individual',
      to: toDigits,
      type: 'interactive',
      interactive: {
        type: 'button',
        body: { text: payload.text },
        action: {
          buttons: payload.buttons.slice(0, 3).map((b) => ({
            type: 'reply',
            reply: {
              id: String(b.id).substring(0, 256),
              title: String(b.title).substring(0, 20),
            },
          })),
        },
      },
    };
  }

  const text = typeof payload === 'string' ? payload : payload?.text || '';
  return {
    messaging_product: 'whatsapp',
    recipient_type: 'individual',
    to: toDigits,
    type: 'text',
    text: { body: text },
  };
}

async function sendWhatsAppMessage(to, payload) {
  const phoneId = (process.env.WHATSAPP_PHONE_NUMBER_ID || '').trim();
  const token = (process.env.WHATSAPP_ACCESS_TOKEN || '').trim();
  const toDigits = toWhatsAppDigits(to);

  if (!phoneId || !token || !toDigits) {
    console.error('[WhatsApp Outbound] Missing PHONE_NUMBER_ID, ACCESS_TOKEN, or recipient');
    return { ok: false, errorCode: 'not_configured', messageId: null };
  }

  try {
    const body = buildMetaPayload(toDigits, payload);
    let result = await postToMeta(phoneId, token, body);
    let errorCode = result.data?.error?.code;

    // 24-hour customer care window fallback: automatically retry with pre-approved template if configured
    const fallbackTemplate =
      payload?.templateFallback || (process.env.WHATSAPP_ALERT_TEMPLATE_NAME || '').trim();
    if (!result.ok && (errorCode === 131047 || errorCode === 131026) && fallbackTemplate) {
      const tplPayload =
        typeof fallbackTemplate === 'object'
          ? { template: fallbackTemplate }
          : {
              template: {
                name: fallbackTemplate,
                languageCode: payload?.templateLanguage || process.env.WHATSAPP_ALERT_TEMPLATE_LANG || 'en_US',
                parameters: payload?.templateParameters || [],
              },
            };
      result = await postToMeta(phoneId, token, buildMetaPayload(toDigits, tplPayload));
      errorCode = result.data?.error?.code;
    }

    const messageId = result.data?.messages?.[0]?.id || null;
    await logMessageEvent({
      channel: 'whatsapp',
      direction: 'outbound',
      phone: toDigits,
      eventType: payload?.eventType || body.type || 'message',
      status: result.ok ? 'sent' : 'failed',
      payloadMeta: {
        http_status: result.status,
        message_id: messageId,
        error_code: errorCode || null,
        error_message: result.data?.error?.message || null,
      },
    }).catch(() => {});

    return {
      ok: result.ok,
      messageId,
      errorCode: errorCode || null,
      error: result.data?.error?.message || null,
      raw: result.data,
    };
  } catch (err) {
    console.error(`[WhatsApp Outbound] Error sending to ${toDigits}:`, err);
    return { ok: false, messageId: null, error: String(err) };
  }
}

async function uploadMediaFileToMeta(filePath, mimeType = 'image/jpeg') {
  const phoneId = (process.env.WHATSAPP_PHONE_NUMBER_ID || '').trim();
  const token = (process.env.WHATSAPP_ACCESS_TOKEN || '').trim();
  if (!phoneId || !token) {
    return { ok: false, errorCode: 'not_configured', mediaId: null };
  }
  const absPath = path.resolve(filePath);
  if (!fs.existsSync(absPath)) {
    return { ok: false, errorCode: 'file_not_found', mediaId: null };
  }

  try {
    const fileBytes = fs.readFileSync(absPath);
    const form = new FormData();
    form.append('messaging_product', 'whatsapp');
    form.append('type', mimeType);
    form.append(
      'file',
      new Blob([fileBytes], { type: mimeType }),
      path.basename(absPath)
    );

    const res = await fetch(`https://graph.facebook.com/${GRAPH_VERSION}/${phoneId}/media`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}` },
      body: form,
    });
    const data = await res.json().catch(() => ({}));
    return {
      ok: res.ok && Boolean(data?.id),
      mediaId: data?.id || null,
      error: data?.error?.message || null,
      errorCode: data?.error?.code || null,
    };
  } catch (err) {
    return { ok: false, mediaId: null, error: String(err) };
  }
}

module.exports = { sendWhatsAppMessage, uploadMediaFileToMeta };
