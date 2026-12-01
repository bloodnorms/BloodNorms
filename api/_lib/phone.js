// ============================================================================
// BloodNorms | api/_lib/phone.js
// Canonical phone normalization & DPDP-compliant masking across channels
// ============================================================================

/**
 * Normalizes a phone string into E.164 format (+91XXXXXXXXXX for India).
 */
function toE164(raw) {
  if (!raw) return '';
  const cleaned = String(raw).replace(/[\s\-()]/g, '');
  if (!cleaned) return '';
  if (cleaned.startsWith('+')) {
    return `+${cleaned.slice(1).replace(/\D/g, '')}`;
  }
  const digits = cleaned.replace(/\D/g, '');
  if (digits.length === 10 && /^[6-9]/.test(digits)) {
    return `+91${digits}`;
  }
  if (digits.length === 12 && digits.startsWith('91')) {
    return `+${digits}`;
  }
  return digits ? `+${digits}` : '';
}

/**
 * Normalizes a phone string into Meta WhatsApp Cloud API recipient format (no '+').
 */
function toWhatsAppDigits(raw) {
  const e164 = toE164(raw);
  return e164.replace(/^\+/, '');
}

/**
 * Extracts trailing 10 digits for flexible Indian phone lookup across formats.
 */
function last10(raw) {
  const digits = String(raw || '').replace(/\D/g, '');
  return digits.length > 10 ? digits.slice(-10) : digits;
}

/**
 * Masks phone number for DPDP-compliant audit/telemetry logs (e.g., +91••••3001).
 */
function maskPhone(raw) {
  const digits = String(raw || '').replace(/\D/g, '');
  if (!digits) return 'unknown';
  const tail = digits.slice(-4);
  if (digits.length >= 12 && digits.startsWith('91')) {
    return `+91••••${tail}`;
  }
  return `••••${tail}`;
}

module.exports = {
  toE164,
  toWhatsAppDigits,
  last10,
  maskPhone,
};
