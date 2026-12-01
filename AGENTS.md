# 🤖 AGENTS.md — AI Coding Agent & Multi-Agent Collaboration Guide

This file defines mandatory operating instructions, architectural invariants, safety boundaries, and verification commands for **human-supervised AI coding agents** (Antigravity, Claude Code, Codex, Cursor, GitHub Copilot Workspace, and autonomous review subagents) contributing to **BloodNorms**.

---

## 1. Repository Architecture Map

| Subsystem | Location | Runtime / Tooling | Key Entrypoints |
|---|---|---|---|
| **Flutter Frontend (Web & Mobile)** | `lib/` | Flutter `3.44.1` (`^3.12.1`), GoRouter, Riverpod | `lib/main.dart`, `lib/app/router.dart`, `lib/features/{requester,donor,bank_console,admin_console}/`, `lib/shared/` |
| **Serverless Backend & Omnichannel Bots** | `api/` & `api/_lib/` | Node.js `22.x` CommonJS (Vercel) | `api/webhook.js`, `api/ai-responder.js`, `api/voice-inbound.js`, `api/voice-donor-outbound.js`, `api/donor-dispatch.js`, `api/emergency-concierge.js`, `api/whatsapp-sender.js` |
| **Database Schema & RPCs** | `supabase/` | PostgreSQL 16 + PostGIS | `supabase/00_master_schema.sql`, `supabase/migrations/0001_init.sql` .. `0024_self_request_guard.sql` |
| **Deployment & CI** | Root & `.github/` | Vercel + GitHub Actions | `vercel.json`, `.vercelignore`, `.github/workflows/ci.yml` |

---

## 2. Hard Invariants (NEVER Break These)

1. **Secret & Bundle Boundary:**
   - **NEVER** read, print, commit, or embed values from `.env` or `.vercel/` into client code, logs, tests, or documentation.
   - **NEVER** add `.env` or `assets/.env` under `assets:` in `pubspec.yaml`. `lib/main.dart` only calls `dotenv.load` when `--dart-define=USE_DOTENV=true` is explicitly compiled.
   - Use `.env.example` for sanitized documentation.
2. **4-Layer Self-Request Guard:**
   - Never allow a requester to receive alerts, confirm, or appear on live tracking for a request matching their own `requester_id`, `phone`, or `whatsapp_number` (trailing 10 digits `last10` comparison).
   - Keep parity across `0024_self_request_guard.sql`, `api/donor-dispatch.js` (`isSelfDonorForRequest`), `lib/features/donor/services/donor_alert_service.dart`, and `lib/features/requester/services/request_search_service.dart`.
3. **Zero Mandatory Post-Acceptance Cooldown (`BR-02` / `BR-03`):**
   - `AppConstants.maleCoolingMonths` and `femaleCoolingMonths` remain `0`; `minHoursBetweenRequests = 0`. Never re-introduce a 3-month / 90-day block hiding consecutive emergency alerts from willing donors.
4. **Gender-Filtered Health Quick-Check:**
   - Items marked `femaleOnly: true` (pregnancy / breastfeeding) MUST never be shown or asked to `male` or `other` donors (`OnboardingHealthStep.questionsForGender` and `api/_lib/donor-registration.js`).
5. **Honest Pan-India Geolocation (No Fake Cities):**
   - Unmatched geocoding returns `{ resolved: false }`.
   - Centroid coordinates (`20.5937, 78.9629`) must never trigger `blood_banks` or donor queries; fallback bank discovery uses real OpenStreetMap Overpass QL (`overpass-api.de` + `overpass.kumi.systems` mirror) + Nominatim (`api/_lib/geo.js` / `LocationService`).
6. **Voice AI Model & Telephony Rules (`api/`):**
   - **NLU (`ai-parser.js`):** Primary `gemini-3.5-flash-lite` -> fallback `gemini-flash-lite-latest` -> fallback OpenRouter. **NEVER pass `thinkingConfig`** on `gemini-3.5-flash-lite` or `gemini-flash-lite-latest` (returns HTTP `400`).
   - **TTS (`twilio.js`):** Default `TWILIO_VOICE_MODE=streaming` streams low-latency Twilio `<Say>` Google Chirp3-HD (`Google.en-IN-Chirp3-HD-Aoede`, `Google.hi-IN-Chirp3-HD-Kore`, `Google.te-IN-Chirp3-HD-Aoede`) for `<150 ms` voice turnaround; opt-in `TWILIO_VOICE_MODE=gemini_wav` uses Primary `gemini-3.8-flash-lite-tts` -> fallback `gemini-2.5-flash-preview-tts` (`Aoede` WAV + `TTS_WAV_CACHE` 80-entry cache + 7-day CDN headers on `/api/voice-inbound?tts=1`).
   - **Zero Audio/Transcript DB Retention:** `voice_calls` stores duration, masked phone (`maskPhone`), outcome, and estimated INR cost only.
   - **Active Listening:** Preserve `isQuestionOrConditional`, `direct_answer`, `mergeAnswerAndNextPrompt`, and `correction: true` slot overwrite handling across `voice-inbound.js`, `voice-donor-outbound.js`, and `donor-registration.js`.
7. **WhatsApp Meta Formatting Caps (`api/whatsapp-sender.js`):**
   - Interactive reply buttons: max **3 buttons**, title max **20 chars**. Interactive lists: max **10 rows**, row title max **24 chars**, section title max **24 chars**. Keep `handleDonorResponse` strictly prioritized before concierge onboarding in `api/webhook.js`.
8. **Database Migration Immutability:**
   - Never delete, rename, or rewrite applied migrations `0001`–`0024`. Add additive, idempotent `0025_<name>.sql` files with `SET search_path = 'public'` on `SECURITY DEFINER` RPCs and explicit `REVOKE`/`GRANT`.
   - Preserve `trg_audit_logs_immutable`, `trg_usage_events_immutable`, Four-Eyes checks (`checker_id <> maker_id`), and `sanitizeCsvCell`.
9. **Respect Build / Deploy / Destructive Action Boundaries:**
   - Do **not** run production deploys (`vercel --prod`) or irreversible DB drops/deletes (`DROP TABLE`, `TRUNCATE`, `DELETE` without `WHERE`) unless explicitly authorized by the user.

---

## 3. Mandatory Verification Commands

After editing code, always run the matching checks before reporting completion:

```powershell
# Flutter lint & type check
flutter analyze --no-fatal-infos --no-fatal-warnings

# Node.js serverless API syntax check
Get-ChildItem -Path api -Recurse -Filter *.js | ForEach-Object { node -c $_.FullName; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE } }
```

If documentation (`README.md`, `CONTRIBUTING.md`, etc.) is edited:
- Never delete existing user-facing architectural documentation unless requested (`README.md` additions must preserve prior sections).
- Verify all referenced filenames, routes, constants, RPC names, and env vars exist verbatim in the repository.

---

## 4. Multi-Agent & PR Collaboration Etiquette

- **Research vs Edit Separation:** Delegate broad read-only scans (`research` role) before multi-file refactors; keep edits modular and preserve unrelated docstrings/comments.
- **Zero Fake Passing Claims:** Report exact command exit codes, counts, and skipped or unexecuted checks honestly.
- **Human Sign-Off Required:** Database migrations (`supabase/migrations/00NN_*.sql`), billing/rate cards (`cost_rate_cards`), Meta/Twilio webhook changes, and privacy/RLS rules always require human maintainer review via [`.github/PULL_REQUEST_TEMPLATE.md`](.github/PULL_REQUEST_TEMPLATE.md).
