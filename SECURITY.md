# 🔒 Security Policy & Responsible Disclosure

Protecting patient families, volunteer donors, blood bank staff, and infrastructure integrity is foundational to **BloodNorms**.

---

## Supported Versions

Only the latest state of the default `main` branch (and corresponding live deployment) receives security updates.

| Version / Branch | Supported |
|---|---|
| `main` (latest commit) | ✅ Active security fixes & hardenings |
| Older feature branches / tags | ❌ Upgrade to `main` |

---

## Reporting a Vulnerability

**Please DO NOT open a public GitHub issue or pull request for security vulnerabilities, exposed credentials, RLS bypasses, or PII leaks.**

Instead, report vulnerabilities privately through either channel:

1. **GitHub Private Vulnerability Reporting:** Use the **Security → Advisories → Report a vulnerability** flow on [`bloodnorms/BloodNorms`](https://github.com/bloodnorms/BloodNorms/security/advisories).
2. **Direct Maintainer Security Desk:** Email **[ops@bloodnorms.org](mailto:ops@bloodnorms.org)** with subject prefix `[SECURITY] BloodNorms: <short summary>`.

Please include:
- Exact affected route, RPC, migration, or Flutter file path.
- Minimal proof-of-concept steps (never test using real patient/donor mobile numbers).
- Impact assessment (e.g., PII disclosure, self-request guard bypass, privilege escalation, SSRF, XSS, or denial-of-service).

Maintainers aim to acknowledge valid security reports within **48 hours** and coordinate remediation before public disclosure.

---

## Architecture Security & Privacy Controls (DPDP Act 2023)

1. **Zero Secret Bundling on Client:**
   - `pubspec.yaml` excludes `.env` from web/mobile assets, and `lib/main.dart` disables `dotenv.load` unless explicitly opted in at compile time (`USE_DOTENV=true`).
   - `.gitignore` excludes `.env`, `.env.*` (except the sanitized `.env.example` template), `*.pem`, `*.key`, and `.vercel/`.
   - Privileged credentials (`SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_JWT_SECRET`, `TWILIO_AUTH_TOKEN`, `WHATSAPP_ACCESS_TOKEN`, `GEMINI_API_KEY`, `OPENROUTER_API_KEY`) run solely inside Vercel Node.js serverless endpoints.
2. **Database Least Privilege & RLS (`0021_harden_performance_and_security.sql`):**
   - `anon` access is scoped by Row Level Security; sensitive operational RPCs (`bank_confirm_donation`, `bank_set_stock`, `dispatch_request_to_donors`, `find_nearby_eligible_donors`, `is_admin`) are revoked from `public` and `anon`.
   - Security-definer functions explicitly pin `SET search_path = 'public'`.
3. **Immutable Accountability & Maker-Checker Governance:**
   - `trg_audit_logs_immutable` (`0008`) and `trg_usage_events_immutable` (`0019`) reject `UPDATE`/`DELETE` with SQLSTATE `42501`.
   - `approval_requests` enforces `four_eyes_check` (`checker_id IS NULL OR checker_id <> maker_id`) for regional broadcasts `> 200` recipients and Tier-3 identifiable exports.
   - Admin CSV exports apply formula-injection neutralization (`sanitizeCsvCell`) and strictly exclude donor health answers.
4. **Telecom & Webhook Hardening:**
   - Voice TTS URLs (`/api/voice-inbound?tts=1`) are signed with HMAC-SHA256 and checked via `crypto.timingSafeEqual`.
   - Inbound WhatsApp verification checks `hub.verify_token` against `WHATSAPP_WEBHOOK_VERIFY_TOKEN`.
   - `voice_calls` stores metadata, masked phone numbers (`maskPhone`), duration, outcome, and INR cost only — **zero call audio or transcripts** are retained in Supabase.
   - User opt-outs (`STOP` / `ఆపండి` / `रोकें`) and suppression checks (`suppression_list`) use SHA-256 `phone_hash` values.
5. **Out of Scope / Prohibited Testing:**
   - Do not run automated load floods against third-party Twilio, Meta WhatsApp, OpenStreetMap Overpass/Nominatim, or Gemini endpoints.
   - Do not place unsolicited test phone calls or WhatsApp messages to real users.
