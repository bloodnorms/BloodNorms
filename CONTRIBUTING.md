# 🤝 Contributing to BloodNorms

Thank you for helping build and strengthen **BloodNorms**, an open-source, Pan-India omnichannel emergency blood & donor coordination platform dual-licensed for code under [`MIT OR Apache-2.0`](LICENSING.md) (with [`CC-BY-4.0`](LICENSING.md) docs/prompts and [`DCO-1.1`](DCO.md) contribution sign-off). Whether you are fixing a UI edge case, adding a new Indian language translation, hardening SQL RLS policies, or improving Voice AI clarity, your contributions directly help families in medical emergencies.

---

## 📋 Table of Contents

- [Code of Conduct](#code-of-conduct)
- [Non-Negotiable Architecture & Clinical Invariants](#non-negotiable-architecture--clinical-invariants)
- [Local Development Setup](#local-development-setup)
- [Branching & Pull Request Workflow](#branching--pull-request-workflow)
- [Subsystem Guidelines (Flutter, Node API, Supabase SQL)](#subsystem-guidelines-flutter-node-api-supabase-sql)
- [Adding Languages & Regional Accessibility](#adding-languages--regional-accessibility)
- [Pre-PR Verification Checklist](#pre-pr-verification-checklist)

---

## Code of Conduct

All contributors must adhere to our [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md). In particular, never use real patient or donor phone numbers in test data, commits, screenshots, or GitHub issues, and keep BloodNorms **100% free and voluntary**.

---

## Non-Negotiable Architecture & Clinical Invariants

Every pull request must preserve these core system guarantees:

1. **4-Layer Self-Request Guard:** A requester's own phone number (`requests.requester_phone`) or `user_id` must never alert, accept, or appear as a self-match across SQL (`supabase/migrations/0024_self_request_guard.sql`), Dispatch API (`api/donor-dispatch.js`), Flutter Donor Alerts (`DonorAlertService`), or Live Tracking (`RequestSearchService`).
2. **Zero Mandatory Post-Acceptance Cooldown:** `maleCoolingMonths = 0`, `femaleCoolingMonths = 0`, and `find_nearby_eligible_donors` (`0022`) must not hide or ban an active donor simply because they accepted a recent request.
3. **Gender-Filtered Health Quick-Check:** Items marked `femaleOnly: true` (e.g., pregnancy/breastfeeding) must remain filtered out for `male` and `other` donors across both Flutter onboarding (`OnboardingHealthStep.questionsForGender`) and omnichannel onboarding (`api/_lib/donor-registration.js`).
4. **Honest Pan-India Geolocation (Zero Fake Cities):** Unknown addresses must return `{ resolved: false }` instead of snapping to any hardcoded fallback city. Unresolved India centroid coordinates (`20.5937, 78.9629`) must not trigger nearby blood bank or donor queries; fallback discovery uses OpenStreetMap Overpass + Nominatim via `api/_lib/geo.js` / `LocationService`.
5. **Privacy & Zero Voice Recording Storage (DPDP Act 2023):** `voice_calls` must never store audio files or call transcripts (metadata/duration/masked phone/outcome/INR cost only). Waiting nearby donor cards remain masked (`phoneRevealed: false`, faded opacity) until a donor confirms.
6. **Client Bundle Secret Hygiene:** Never add `.env` or API secrets to `pubspec.yaml` assets (`assets:` must not bundle `.env`). Privileged secrets (`SUPABASE_SERVICE_ROLE_KEY`, `TWILIO_AUTH_TOKEN`, `WHATSAPP_ACCESS_TOKEN`, `GEMINI_API_KEY`, `OPENROUTER_API_KEY`) live strictly in server environment variables and `.env` (gitignored).
7. **Immutable Audit & Four-Eyes Governance:** Never weaken `trg_audit_logs_immutable`, `trg_usage_events_immutable`, CSV cell formula sanitization (`sanitizeCsvCell`), or `approval_requests` Four-Eyes checks (`checker_id <> maker_id`).

---

## Local Development Setup

### Prerequisites
- **Flutter SDK:** `3.44.1` (`stable` channel, Dart SDK `^3.12.1`)
- **Node.js:** `22.x` (for Vercel serverless API routes under `api/`)
- **Supabase Project or Supabase CLI** (for PostgreSQL + PostGIS migrations `0001`–`0024`)

### Bootstrap Steps
```powershell
git clone https://github.com/bloodnorms/BloodNorms.git
cd BloodNorms

# 1. Create local env file from the sanitized template (NEVER commit .env)
Copy-Item .env.example .env

# 2. Install Flutter dependencies
flutter pub get
```

Edit `.env` only with your own development/sandbox Supabase, Twilio, Meta WhatsApp, and Gemini test keys. Never paste production keys into client code or tracked files.

---

## Branching & Pull Request Workflow

1. **Fork** the repository on GitHub (`bloodnorms/BloodNorms`) and create a focused branch from `main`:
   - `feat/<short-topic>` — new features or localization support
   - `fix/<short-topic>` — bug fixes or edge-case guards
   - `docs/<short-topic>` — documentation improvements
   - `migration/<short-topic>` — additive Supabase SQL schema/RPC changes
2. Keep commits small, descriptive, scoped to one subsystem when possible, and signed off under our [**Developer Certificate of Origin (`DCO-1.1`)**](DCO.md):
   ```powershell
   git commit -s -m "feat(donor): describe change clearly"
   ```
3. Fill out `.github/PULL_REQUEST_TEMPLATE.md` completely when opening your PR (document any newly added packages in [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md) and follow brand rules in [`TRADEMARKS.md`](TRADEMARKS.md)).
4. All 3 CI gates in [`.github/workflows/ci.yml`](.github/workflows/ci.yml) (`flutter-quality-gate`, `serverless-api-gate`, `database-lint`) must pass before merge.

---

## Subsystem Guidelines (Flutter, Node API, Supabase SQL)

### 1. Flutter Frontend (`lib/`)
- Architecture follows thin screens (`screens/`), composable widgets (`widgets/`), controllers/notifiers (`controllers/`, `providers/`), and data services (`services/`) under `lib/features/{requester,donor,bank_console,admin_console}/`.
- Routing is centralized in `lib/app/router.dart` (`GoRouter`). Preserve deep links (`/live/:id`, `/b`, `/donor?donorId=...`, `/donor/ticket/:id`).
- Theme is intentionally **Light-Only Clinical (`ThemeMode.light`)** built from `BrandColors` and `BrandTypography` for outdoor readability in hospital settings.
- Keep comments and docstrings intact unless modifying the documented behavior directly.

### 2. Serverless API (`api/` & `api/_lib/`)
- Pure Node.js CommonJS modules deployed directly by Vercel (`vercel.json` leaves `/api/*` untouched by SPA fallback). Keep zero heavy transpiler dependencies unless strictly justified.
- **Voice AI (`voice-inbound.js`, `voice-donor-outbound.js`, `ai-parser.js`, `ai-voice-brain.js`, `twilio.js`):**
  - Never pass `thinkingConfig` to `gemini-3.5-flash-lite` or `gemini-flash-lite-latest` (causes HTTP `400`).
  - Keep Voice AI responses short (`<= 22` words, zero markdown/emojis/keypad prompts) and route caller questions cleanly through `direct_answer` + `mergeAnswerAndNextPrompt`.
  - Use `<Play>` signed WAV URLs (`gemini-3.8-flash-lite-tts` + `TTS_WAV_CACHE`) with automatic `<Say>` Google Chirp3-HD fallback.
- **WhatsApp (`webhook.js`, `ai-responder.js`, `whatsapp-sender.js`):**
  - Keep Meta interactive caps valid (`<= 3` reply buttons, max `20`-char button titles; `<= 10` list rows, max `24`-char titles).

### 3. Supabase Migrations & RPCs (`supabase/migrations/`)
- Never edit or delete historically applied migrations `0001`–`0024`; always create the next sequential file (`0025_<description>.sql`) idempotently (`CREATE OR REPLACE FUNCTION`, `IF NOT EXISTS`).
- Always declare `SET search_path = 'public'` on `SECURITY DEFINER` functions, include explicit `REVOKE` / `GRANT` statements matching least-privilege rules from `0021`, and document new tables/RPCs in `README.md`.

---

## Adding Languages & Regional Accessibility

BloodNorms currently serves **English (`en`)**, **Hindi (`hi`)**, and **Telugu (`te`)**:
- **UI Strings:** `lib/shared/i18n/app_localizations.dart`
- **Voice AI & Onboarding Prompts / Regex Parsers:** `api/_lib/ai-voice-brain.js`, `api/_lib/ai-parser.js`, and `api/_lib/twilio.js` (`voiceForLanguage` + speech hints)
- **Humanitarian Tone:** Emergency prompts must stay calm, plainspoken, free of technical jargon, and respectful of regional phone etiquette.

---

## Pre-PR Verification Checklist

Run these locally before pushing:

```powershell
# 1. Flutter static analysis
flutter analyze --no-fatal-infos --no-fatal-warnings

# 2. Node.js syntax check across every serverless endpoint & helper
Get-ChildItem -Path api -Recurse -Filter *.js | ForEach-Object { node -c $_.FullName; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE } }

# 3. Verify no .env secrets or build artifacts are staged
git status
git diff --cached
```

See also [AGENTS.md](AGENTS.md) for AI-assisted coding guidelines and [SECURITY.md](SECURITY.md) for reporting vulnerabilities.
