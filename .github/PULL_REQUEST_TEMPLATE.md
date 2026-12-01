## 🔍 Summary of Changes

Describe what this pull request changes and why. Link related issues (e.g., `Fixes #123`).

---

## 🧩 Subsystems Modified

- [ ] Flutter Requester / Live Tracking UI (`lib/features/requester/`)
- [ ] Flutter Donor Onboarding / Portal (`lib/features/donor/`)
- [ ] Blood Bank Console (`lib/features/bank_console/`)
- [ ] Executive Admin Command Center (`lib/features/admin_console/`)
- [ ] WhatsApp Webhook / Concierge (`api/webhook.js`, `api/ai-responder.js`, `api/whatsapp-sender.js`)
- [ ] Multilingual Voice AI (`api/voice-inbound.js`, `api/voice-donor-outbound.js`, `api/_lib/`)
- [ ] Dispatch & Self-Request Guard (`api/donor-dispatch.js`)
- [ ] Pan-India Geolocation / OpenStreetMap (`api/_lib/geo.js`, `lib/shared/services/location_service.dart`)
- [ ] Supabase SQL Migrations / RPCs (`supabase/migrations/00NN_*.sql`)
- [ ] Open-Source / Community Docs (`README.md`, `CONTRIBUTING.md`, `AGENTS.md`, `SECURITY.md`)

---

## 🛡️ Mandatory Architecture & Privacy Checklist

- [ ] **No Secrets Committed:** `.env` values are excluded; no credentials inside `lib/` or `pubspec.yaml` assets.
- [ ] **Self-Request Guard Intact:** Same requester phone/user ID cannot alert or accept their own request (`0024`, `donor-dispatch.js`, `DonorAlertService`, `RequestSearchService`).
- [ ] **Cooldown Policy Intact:** Zero mandatory 3-month/90-day lockout blocking consecutive donor responses.
- [ ] **Gender-Aware Health Check:** Pregnancy/breastfeeding checks remain filtered (`femaleOnly: true`) for male/other donors.
- [ ] **Voice AI Safety:** Zero `thinkingConfig` passed to `gemini-3.5-flash-lite`; `voice_calls` retains no audio/transcripts.
- [ ] **Additive SQL Only:** Migrations `0001`–`0024` are untouched; new RPCs specify `SET search_path = 'public'` and least-privilege `GRANT`s.
- [ ] **Documentation Updated:** Updated `README.md` / `AGENTS.md` / `.env.example` / `THIRD_PARTY_LICENSES.md` if routes, dependencies, options, env vars, or schemas changed.
- [ ] **Developer Certificate of Origin (`DCO-1.1`):** I certify my contribution meets all terms in [`DCO.md`](../DCO.md) (`git commit -s` signed-off) under `MIT OR Apache-2.0` (code/SQL) and `CC-BY-4.0` (docs/prompts).

---

## ✅ Local Verification Results

Paste exact output/exit codes from running:
```powershell
flutter analyze --no-fatal-infos --no-fatal-warnings
Get-ChildItem -Path api -Recurse -Filter *.js | ForEach-Object { node -c $_.FullName }
```
