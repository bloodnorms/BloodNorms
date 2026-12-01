# 🩸 BloodNorms

> **Pan-India Emergency Blood Coordination Network — Live Mobile, Web, WhatsApp AI & Natural Voice AI Calls.**

BloodNorms connects patients needing emergency blood with nearby verified partner blood banks, live OpenStreetMap public blood centers, and volunteer blood donors across **all of India** in real time.

Instead of relying on static directories or manual forwarding, BloodNorms coordinates emergencies across **four synchronized channels**: a **Flutter cross-platform app** (Web, Android, iOS), a **Supabase PostgreSQL + PostGIS backend**, a **Meta WhatsApp Cloud AI bot** (`+91 90524 93747`), and **Twilio Natural Multilingual AI Voice Calls** (`+1 570 388 1774`), backed by a **24/7 Emergency Helpline** (`+91 98494 97911`).

---

## 📋 Table of Contents

1. [Production Endpoints & Live Channels](#-production-endpoints--live-channels)
2. [How the System Works End-to-End](#-how-the-system-works-end-to-end)
3. [System Architecture](#-system-architecture)
4. [Technology Stack](#-technology-stack)
5. [Application Portals (`/`, `/b`, `/donor`, `/bank`, `/admin`)](#-application-portals)
6. [Natural Multilingual Voice AI & WhatsApp Backend (`/api`)](#-natural-multilingual-voice-ai--whatsapp-backend-api)
7. [Cross-Channel Dispatch & Anti-Confusion Sync](#-cross-channel-dispatch--anti-confusion-sync)
8. [Pan-India Live Geocoding & Blood Bank Discovery](#-pan-india-live-geocoding--blood-bank-discovery)
9. [Database Architecture & Migrations (`0001`–`0023`)](#-database-architecture--migrations)
10. [Navigation & Routing](#-navigation--routing)
11. [Design System & Internationalization](#-design-system--internationalization)
12. [Security, Privacy & DPDP Act Compliance](#-security-privacy--dpdp-act-compliance)
13. [Environment Configuration](#-environment-configuration)
14. [Deployment & Webhook Configuration (Vercel, Twilio, Meta)](#-deployment--webhook-configuration)
15. [Project Structure & Testing](#-project-structure--testing)

---

## 🌐 Production Endpoints & Live Channels

| Channel / Service | Endpoint / Identifier | Role |
|---|---|---|
| **Web Application & API** | `https://bloodnorms.vercel.app` | Flutter Web PWA + Vercel Node.js serverless endpoints |
| **Supabase Backend** | `https://ixrborkhofxlxbedpang.supabase.co` | PostgreSQL 16 + PostGIS, Realtime WebSockets, RLS, RPCs |
| **WhatsApp AI Concierge** | `+91 90524 93747` (`https://wa.me/919052493747?text=Hi`) | Meta Cloud API webhook at `/api/webhook` |
| **Voice AI Call Line** | `+1 570 388 1774` | Twilio Programmable Voice AI at `/api/voice-inbound` |
| **24/7 Emergency Helpline** | `+91 98494 97911` (`tel:+919849497911`) | Direct urgent desk helpline & fallback requester support |

---

## ⚡ How the System Works End-to-End

1. **Unified Conversational Entry (`"Hi"` on WhatsApp or Calling `+1 570 388 1774`)**
   - **On Phone Calls (Natural Human AI — No "Press 1 / Press 2"):**
     1. When you call `+1 570 388 1774` (or answer an outgoing donor alert call), **Priya** greets you in warm conversational speech and immediately asks which language you prefer — **English, Hindi, or Telugu**.
     2. The voice synthesizer (`Polly.Kajal-Neural` for `en-IN`, `Google.hi-IN-Wavenet-E` for `hi-IN`, `Google.te-IN-Standard-A` for `te-IN`) and speech recognizer (`phone_call` enhanced STT) switch to your chosen language immediately.
     3. Priya talks naturally in short human sentences (powered by OpenRouter LLM + Gemini 3.8 Flash fallback) and asks whether you **need emergency blood** or want to **become a volunteer donor**.
   - **On WhatsApp (`+91 90524 93747`):**
     - Messaging `"Hi"` opens the interactive Role Selector with buttons for **🩸 Need Blood** or **🤝 Become a Donor**.

2. **Donor Onboarding (Web `/donor/onboarding`, WhatsApp, or Phone Call)**
   - Collects Donor Charter consents (6 ethics & DPDP Act terms), Full Name, Age (`18–65`), Gender, Weight (`≥ 45 kg`), Blood Group (`A+..O-`), Platelets willingness, **all 10 NBTC clinical health screening checks**, Geocoded City/Area/Pincode (or WhatsApp GPS pin), and Maximum Travel Radius (`3–100 km`).
   - Saves donor profile to `public.donors` and GPS home point to `public.donor_location`. Voice registrations automatically send a WhatsApp confirmation pass card too.

3. **Pan-India Emergency Request & Instant Dual-Channel Dispatch**
   - Requesters can submit via the **Web/Mobile 6-step Wizard**, **WhatsApp bot**, or **AI Voice Call**.
   - Location resolves cleanly anywhere in India via 6-digit Indian pincode lookup or OpenStreetMap Nominatim + Overpass discovery.
   - Nearest **Verified Partner Blood Banks** (live stock in Supabase) within 100 km are surfaced first, followed by live **OpenStreetMap public blood banks** nearby when no partner bank is in that city.
   - `POST /api/donor-dispatch` fans out to up to 5 eligible matching donors within radius and sends **both** a **Meta WhatsApp Interactive Alert** AND an **Outbound Twilio AI Phone Call** in parallel.

4. **Cross-Channel Confirmation & Hospital Verification**
   - Confirming on the **Phone Call** generates/uses the 6-digit OTP **Donor Pass** and immediately messages the donor on WhatsApp (so they don't get confused and reply twice).
   - Confirming on **WhatsApp** or inside the **Donor App** cancels still-ringing outbound calls so the donor's phone stops ringing.
   - Once **3 donors** confirm (Target Cap), remaining ringing calls are automatically canceled via Twilio REST API.
   - At the hospital/blood bank, staff verify the donor's 6-digit OTP code in `/bank`, updating `donations`, incrementing `donations_count`, and issuing milestone badges.

---

## 🏗️ System Architecture

```
┌────────────────────────────────────────────────────────────────────────────┐
│                           CLIENT LAYER (Flutter)                           │
│                                                                            │
│   Requester (/)   │   Public Banks (/b)   │   Donor (/donor)               │
│   Bank Console (/bank)                    │   Admin Command Center (/admin)│
│            Flutter Web + Android + iOS (GoRouter, Riverpod, OSM)           │
└───────────────────┬───────────────────────────────┬────────────────────────┘
                    │ supabase_flutter SDK          │ HTTP POST (/api/donor-dispatch)
                    ▼                               ▼
┌────────────────────────────────────┐    ┌──────────────────────────────────┐
│         SUPABASE BACKEND           │    │    VERCEL SERVERLESS (/api)      │
│                                    │    │                                  │
│ • PostgreSQL 16 + PostGIS 3.4      │◄──►│ • webhook.js (Meta WhatsApp)     │
│ • 23 SQL Migrations (0001..0023)   │    │ • ai-responder.js (WA Concierge) │
│ • Realtime (requests, stock, camps)│    │ • voice-inbound.js (Twilio AI)   │
│ • Storage (proof slips) & pg_cron  │    │ • voice-donor-outbound.js        │
└────────────────────────────────────┘    │ • donor-dispatch.js (Dual Fanout)│
                                          │ • emergency-concierge.js         │
                                          │ • whatsapp-sender.js             │
                                          └─────────┬───────────────┬────────┘
                                                    │               │
                        ┌───────────────────────────┘               └───────────────────────────┐
                        ▼                                                                       ▼
       ┌─────────────────────────────────┐                                     ┌─────────────────────────────────┐
       │   META WHATSAPP CLOUD API       │                                     │   TWILIO PROGRAMMABLE VOICE     │
       │   • Interactive Buttons & Lists │                                     │   • Spoken Language First       │
       │   • 24h Utility Template Fallbk │                                     │   • Neural Voices (EN/HI/TE)    │
       └─────────────────────────────────┘                                     │   • Outbound Call Cancellation  │
                                                                               └─────────────────────────────────┘
                        ▲                                                                       ▲
                        └───────────────── OpenRouter LLM + Gemini 3.8 Flash ───────────────────┘
                                           + OpenStreetMap Nominatim & Overpass API
```

---

## 🛠️ Technology Stack

### Frontend (`lib/`)
| Technology | Purpose |
|---|---|
| **Flutter (`sdk ^3.12.1`)** | Cross-platform Web PWA, Android, and iOS codebase |
| **go_router (`^14.6.2`)** | Declarative deep linking (`/`, `/b`, `/live/:id`, `/track/:id`, `/donor`, `/bank`, `/admin`) |
| **supabase_flutter (`^2.8.0`)** | PostgreSQL queries, RPC calls, Auth, Storage, Realtime subscriptions |
| **flutter_map (`^7.0.2`) + latlong2 (`^0.9.1`)** | Live OpenStreetMap map tiles & expanding radar search rings |
| **geolocator (`^13.0.2`)** | Live browser/device GPS acquisition |
| **http (`^1.2.2`)** | OpenStreetMap Nominatim/Overpass queries & Vercel dispatch API triggers |
| **flutter_riverpod (`^2.6.1`)** | App scope & reactive controller bindings |
| **intl (`^0.20.1`)** | English, Hindi, and Telugu localization formatting |
| **url_launcher (`^6.3.1`)** | `tel:` helpline/donor dialing & `wa.me` deep links |
| **shared_preferences (`^2.3.3`)** | Local donor session ID & draft persistence |

### Serverless API (`api/` on Node.js 22 / Vercel)
| Technology | Purpose |
|---|---|
| **Vercel Node.js Functions** | 7 HTTP serverless endpoints + 7 internal modules in `api/_lib/` |
| **OpenRouter API** | Low-latency primary conversational NLU & human reply engine (`reasoning` disabled for sub-second voice turns) |
| **Google Gemini (`gemini-3.8-flash`)** | Automatic AI JSON/voice fallback engine |
| **Twilio Programmable Voice** | Natural speech `<Gather input="speech">` conversations, neural TTS, outbound calls, & active call cancellation |
| **Meta WhatsApp Cloud API (v22.0)** | Interactive buttons, lists, GPS pin parsing, & template fallback |
| **OpenStreetMap Nominatim & Overpass** | Zero-cost Pan-India geocoding & public blood bank discovery |

---

## 👥 Application Portals

### 1. Requester Portal (`/`, `/group` → `/live/:id`, `/b`)
- **6-Step Emergency Wizard:**
  1. `/group` — Blood group selector (`A+` through `O-`, optional compatible groups)
  2. `/units` — Units needed (`1–10`) + Urgency (`Now`, `6h`, `24h`, `Planned`)
  3. `/location` — Live GPS, Pan-India OSM Nominatim search, 6-digit pincode, or draggable map pin
  4. `/banks` — Partner blood banks with live Supabase stock (`<= 100 km`) or live OpenStreetMap Overpass blood banks
  5. `/details` — Patient name, age, requester phone, optional prescription upload
  6. `/review` — Final review → creates row in `requests` + triggers `POST /api/donor-dispatch` (simultaneous WhatsApp + Twilio AI calls)
- **Live Tracking Radar (`/live/:id`, `/track/:id`, `/r/:id`):** Realtime radar rings, accepted donor cards, masked contact reveal rules, and 6-digit OTP confirmation.
- **Public Blood Banks Directory (`/b`):** Pan-India search bar, OSM map pins, stock badges, and click-to-call / WhatsApp links.

### 2. Volunteer Donor Portal (`/donor`)
- **Tabs:** Home dashboard (availability toggle, donation count, active requests), Alerts (`/donor/alerts`), Blood Camps (`/donor/camps` with real distance filtering), and Profile (`/donor/profile` with milestone badges & travel radius updates).
- **Onboarding (`/donor/onboarding`):** Material 3 multi-step wizard matching WhatsApp/Voice clinical screening & Consent Charter rules.
- **Donor Pass Ticket (`/donor/ticket/:id`):** Realtime request status listener, 6-digit OTP pass display, and hospital navigation.

### 3. Blood Bank Staff Console (`/bank`)
- **Live Stock Management:** Per-component (`whole_blood`, `red_cells`, `platelets`, `plasma`) stock updates backed by `bank_set_stock` RPC & `bank_stock_history` trigger.
- **Donation Confirmation:** 6-digit OTP validation (`bank_confirm_donation` RPC) awarding trust upgrades & donor milestones.
- **Expected Donors & Camps:** View confirmed incoming donors and create/manage scheduled blood drives with live geocoded camp coordinates.

### 4. Admin Command Center (`/admin`)
- Responsive navigation across Overview Cockpit, Active Requests Radar, Donors Registry & Live City Distribution card, Blood Banks Operations & Stock Matrix, Geo-Targeted Broadcasts (`AdminBroadcastService` querying live `donors` + `donor_location` with four-eyes approval >200 recipients), AI Voice Prompt Evaluator, WhatsApp Templates, Audit Logs, DPDP Exports (live masked CSV generation), and Platform Kill Switch.

---

## 🎙️ Natural Multilingual Voice AI & WhatsApp Backend (`/api`)

### Deployed Vercel Serverless Endpoints (`api/*.js`)
| Endpoint | Function |
|---|---|
| `GET/POST /api/webhook` | Meta WhatsApp webhook handshake + inbound text/interactive/location router & delivery receipts |
| `POST /api/voice-inbound` | Twilio incoming voice gateway: **asks Language (`EN / HI / TE`) first**, then handles conversational **Need Blood** & **Become a Donor** intake with zero keypad menus |
| `POST /api/voice-donor-outbound` | Twilio outbound donor alert IVR: asks preferred language, explains patient urgency naturally, answers donor questions via AI, verifies clinical safety, & confirms OTP pass |
| `POST /api/donor-dispatch` | Dual-channel fan-out (`WhatsApp + Twilio Call`), `action: dispatch | widen | stop | sync_accept`, & cross-channel sync engine |
| `api/ai-responder.js` | Stateful WhatsApp `"Hi"` menu, role router, & Pan-India blood request concierge |
| `api/emergency-concierge.js` | Request creation, hospital/patient NLU parser (`parsePatientDetails`), & formatted blood bank summaries |
| `api/whatsapp-sender.js` | Meta Graph API v22.0 client with interactive buttons/lists, `131047` template fallback (`WHATSAPP_ALERT_TEMPLATE_NAME`), & `message_events` logging |

### Shared Internal Modules (`api/_lib/`)
| Module | Responsibility |
|---|---|
| `ai-voice-brain.js` | Human-like coordinator **"Priya"** persona (`converseVoiceTurn`, `localizeVoiceAnnouncement`, localized EN/HI/TE speech prompts) |
| `ai-parser.js` | Language detection (`parseLanguageChoice`), blood group normalization (`be negative` → `B-`), role/number/gender parsing, OpenRouter (reasoning off) + Gemini 3.8 Flash JSON extraction |
| `donor-registration.js` | Shared donor onboarding & 10-check clinical screening state machine used by both WhatsApp and Voice AI |
| `twilio.js` | Twilio REST Calls API (`createOutboundCall`, `cancelOrEndCall`), neural voice mapping (`Polly.Kajal-Neural`, `Google.hi-IN-Wavenet-E`, `Google.te-IN-Standard-A`), and speech-only `<Gather input="speech">` TwiML builder |
| `geo.js` | Pan-India pincode RPC (`pincode_lookup`), OSM Nominatim geocoder/reverse-geocoder, & Overpass blood bank finder |
| `phone.js` | E.164 (`+91...`), WhatsApp digits (`91...`), & 10-digit tail matching |
| `supabase.js` | PostgREST helper (`sbFetch`, `sbRpc`), `inbound_sessions`, `voice_calls`, & `message_events` persistence |

---

## 🔄 Cross-Channel Dispatch & Anti-Confusion Sync

When a blood request triggers `donor-dispatch.js`:
1. Both Meta WhatsApp interactive buttons (`✅ Yes, I Can Donate` / `❌ Not Available`) and an outbound Twilio AI Call launch in parallel (`Promise.allSettled`).
2. **If the donor confirms or declines on the Phone Call:**
   - `confirmContactByChannel(..., 'voice')` atomically updates `request_contacts` (`confirmed_channel = 'voice'`, `channel_status_call = 'confirmed_accepted'`).
   - Immediately sends a WhatsApp message confirming the action (plus 6-digit OTP Donor Pass & tracking link if accepted) explicitly stating **no further WhatsApp reply is needed**.
   - Tapping the older WhatsApp alert button afterward returns a clean informational message referencing the call confirmation.
3. **If the donor confirms or declines on WhatsApp or in the App:**
   - Cancels the donor's still-ringing outbound Twilio call immediately via `cancelOrEndCall(call_sid)`.
   - Once **3 donors** confirm (`MAX_ACTIVE_DONORS_TARGET = 3`), `cancelRingingCallsForRequest()` ends all remaining ringing calls for that request.

---

## 🗺️ Pan-India Live Geocoding & Blood Bank Discovery

BloodNorms has **zero hardcoded city lock-ins or fake fallback pins**:
- Unknown queries return `{ resolved: false }` instead of snapping to any fixed city.
- Searches resolve anywhere across India via:
  1. Direct GPS coordinates (`lat`, `lng`) with OSM Nominatim reverse geocoding.
  2. 6-digit Indian pincode lookup (`pincode_lookup` Supabase RPC + Nominatim postal fallback).
  3. OpenStreetMap Nominatim free-text search (`countrycodes=in`).
- Blood Bank discovery (`geo.js` & `BloodBankService`) checks verified Supabase partner banks within 100 km first, then queries OpenStreetMap Overpass/Nominatim live for real public blood banks around that coordinate.
- When no partner donors exist near a requested hospital coordinate, dispatch returns `0` matches cleanly instead of leaking distant donors from another city.

---

## 🗄️ Database Architecture & Migrations

**PostgreSQL 16 + PostGIS 3.4** on Supabase (`ixrborkhofxlxbedpang.supabase.co`), spanning **23 forward-only SQL migrations** (`supabase/migrations/0001_init.sql` → `0023_pan_india_helpline_settings.sql`):

- **Latest Synchronization Migrations:**
  - `0022_voice_and_omnichannel_sync.sql`: Adds full donor onboarding columns to `public.donors`, adds `call_sid`, `wa_message_id`, `confirmed_channel`, `channel_status_*`, `contacted_at`, `decided_at` to `public.request_contacts`, unique `session_key` indexing on `inbound_sessions`, updates `dispatch_request_to_donors` to queue `'calling'` state (removing synthetic auto-accept), and enables voice & WhatsApp settings.
  - `0023_pan_india_helpline_settings.sql`: Removes legacy `pilot_city` from `app_settings`, sets `coverage_region = "Pan-India"`, updates `helpline_phone = "+919849497911"`, sets `telephony_settings` (`provider: "Twilio"`, `caller_id: "+15703881774"`), and sets Pan-India AI voice system prompts.

---

## 🧭 Navigation & Routing

| Path | Screen | Access |
|---|---|---|
| `/` | `HomeScreen` | Public entry hub |
| `/group` → `/units` → `/location` → `/banks` → `/details` → `/review` | 6-Step Requester Wizard | Emergency requester flow |
| `/live/:id`, `/track/:id`, `/r/:id` | `LiveTrackingScreen` | Realtime radar & OTP verification |
| `/b` | `PublicBanksScreen` | Pan-India blood banks directory |
| `/donor`, `/donor/alerts`, `/donor/camps`, `/donor/profile` | `DonorHomeScreen` | Donor dashboard & camps |
| `/donor/onboarding` | `DonorOnboardingScreen` | Volunteer donor registration |
| `/donor/ticket/:id` | `DonorTicketScreen` | Active donor pass ticket |
| `/bank` | `BankConsoleScreen` | Blood bank operations console |
| `/admin` | `AdminConsoleScreen` | Admin command center |

---

## 🎨 Design System & Internationalization

- **Light-Only Clinical Aesthetic:** Pure white surfaces (`#FFFFFF`), soft containers (`#F8F9FA`), subtle slate borders (`#E8EAED`), high-contrast ink actions (`#1F1F1F`), and clear semantic emergency/status accents.
- **Languages Supported:**
  - Client UI: English (`en`), Telugu (`te`), Hindi (`hi`) via `AppLocalizations` (`lib/shared/i18n/localized_strings.dart`).
  - Voice AI Calls: Real-time conversational speech in **English (`en-IN`)**, **Hindi (`hi-IN`)**, and **Telugu (`te-IN`)** selected by the user at the start of every call.

---

## 🔒 Security, Privacy & DPDP Act Compliance

- **Client Bundle Secret Safety:** `.env` is **never** bundled in `pubspec.yaml` web assets and is excluded from browser builds. Server-side keys (`SUPABASE_SERVICE_ROLE_KEY`, `TWILIO_AUTH_TOKEN`, `WHATSAPP_ACCESS_TOKEN`, `OPENROUTER_API_KEY`, `GEMINI_API_KEY`) live strictly in Vercel Server Environment Variables and root `.env` (gitignored).
- **Donor PII Partitioning:** Requesters only view masked/first-name cards until confirmation rules apply; phone opt-outs use SHA-256 hashed suppression (`suppression_list`); `audit_logs` and `usage_events` enforce DB immutability triggers.

---

## ⚙️ Environment Configuration

Server environment variables required in `.env` (local verification) and **Vercel Project Environment Variables**:

```env
# ── Supabase ─────────────────────────────────────────────────────────────────
SUPABASE_URL=https://ixrborkhofxlxbedpang.supabase.co
SUPABASE_ANON_KEY=<supabase-anon-key>
SUPABASE_PUBLISHABLE_KEY=<supabase-publishable-key>
SUPABASE_SERVICE_ROLE_KEY=<supabase-service-role-key>
SUPABASE_JWT_SECRET=<supabase-jwt-secret>
SUPABASE_DB_URL=https://ixrborkhofxlxbedpang.supabase.co/rest/v1/

# ── Pan-India Maps & Geocoding ───────────────────────────────────────────────
OSM_TILE_SERVER=https://tile.openstreetmap.org/{z}/{x}/{y}.png
OSM_NOMINATIM_URL=https://nominatim.openstreetmap.org/

# ── Twilio Programmable Voice ────────────────────────────────────────────────
TWILIO_ACCOUNT_SID=<twilio-account-sid>
TWILIO_AUTH_TOKEN=<twilio-auth-token>
TWILIO_PHONE_NUMBER=+15703881774
PUBLIC_BASE_URL=https://bloodnorms.vercel.app
BLOODNORMS_API_URL=https://bloodnorms.vercel.app

# ── Meta WhatsApp Cloud API ──────────────────────────────────────────────────
WHATSAPP_PHONE_NUMBER_ID=1427256480473692
WHATSAPP_BUSINESS_ACCOUNT_ID=1377691520897369
WHATSAPP_ACCESS_TOKEN=<meta-access-token>
WHATSAPP_WEBHOOK_VERIFY_TOKEN=bloodnorms_wa_verify
WHATSAPP_DISPLAY_PHONE=+919052493747
# Optional approved Utility template for cold outreach outside 24h window:
# WHATSAPP_ALERT_TEMPLATE_NAME=blood_emergency_alert
# WHATSAPP_ALERT_TEMPLATE_LANG=en_US

# ── Conversational AI & Helpline ─────────────────────────────────────────────
OPENROUTER_API_KEY=<openrouter-key>
OPENROUTER_MODEL=nvidia/nemotron-3.5-lightning:free
GEMINI_API_KEY=<gemini-key>
EMERGENCY_HELPLINE_PHONE=+919849497911
APP_ENVIRONMENT=production
DEBUG_MODE=false
```

---

## 🚀 Deployment & Webhook Configuration

### 1. Build & Deploy to Vercel
```powershell
cd c:\BloodNorms
flutter pub get
flutter analyze --no-fatal-infos
flutter build web -o public
$env:NODE_OPTIONS="--dns-result-order=ipv4first"
vercel --prod --yes
```
> `.vercelignore` excludes `build/`, `.dart_tool/`, native platform folders, and docs so deployments upload cleanly to Vercel alongside the 7 serverless routes under `api/`.

### 2. Twilio Console Voice Webhook Configuration
For `+15703881774` under **Twilio Console → Phone Numbers → Manage → Active numbers**:
- **Configure with:** Webhook, TwiML Bin, Function, Studio Flow, Proxy Service
- **A call comes in:** **Webhook** → `https://bloodnorms.vercel.app/api/voice-inbound` (**HTTP POST**)
- **Call status changes:** `https://bloodnorms.vercel.app/api/voice-inbound?event=status` (**HTTP POST**)
- **Dialing Geo-Permissions (Voice):** Enable **India (`+91`)** under **Voice → Settings → Geo Permissions**.
- **Account Tier:** Upgrade out of **Trial** to place outbound calls to any Indian donor number without manually adding each mobile to Verified Caller IDs.

### 3. Meta WhatsApp Webhook Configuration
In **Meta App Dashboard → WhatsApp → Configuration → Webhook**:
- **Callback URL:** `https://bloodnorms.vercel.app/api/webhook`
- **Verify Token:** `bloodnorms_wa_verify`
- **Subscribed Fields:** `messages`

---

## 📁 Project Structure & Testing

### Repository Layout
```
BloodNorms/
├── api/                         # Vercel Serverless Endpoints (Node.js)
│   ├── webhook.js               # Meta WhatsApp webhook
│   ├── ai-responder.js          # Unified WhatsApp role menu & intake concierge
│   ├── voice-inbound.js         # Twilio inbound multilingual human AI call handler
│   ├── voice-donor-outbound.js  # Twilio outbound donor alert AI call handler
│   ├── donor-dispatch.js        # Dual-channel WhatsApp + Voice dispatcher & sync
│   ├── emergency-concierge.js   # Request creation & Pan-India bank reply formatter
│   ├── whatsapp-sender.js       # Meta Cloud API sender + template fallback
│   └── _lib/                    # ai-voice-brain.js, ai-parser.js, donor-registration.js,
│                                # geo.js, phone.js, supabase.js, twilio.js
├── lib/                         # Flutter Application (Requester, Donor, Bank, Admin)
├── public/                      # Compiled Flutter Web output served by Vercel
├── supabase/
│   ├── 00_master_schema.sql
│   └── migrations/              # 23 SQL migrations (0001..0023)
├── vercel.json                  # SPA fallback rewrite + /api bypass
└── .github/workflows/ci.yml     # Flutter lint + Node API syntax + SQL migration check
```

### Verification Commands
```powershell
# Flutter static analysis
flutter analyze --no-fatal-infos

# Node.js syntax check on all serverless API files
Get-ChildItem -Path api -Recurse -Filter *.js | ForEach-Object { node -c $_.FullName }
```

---

> *BloodNorms Emergency Blood Network · Production Helpline: **+91 98494 97911** · WhatsApp: **+91 90524 93747** · Voice AI: **+1 570 388 1774***
