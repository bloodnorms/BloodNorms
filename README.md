# 🩸 BloodNorms — Pan-India Omnichannel Emergency Blood & Donor Coordination Platform

[![Flutter Web & Mobile](https://img.shields.io/badge/Frontend-Flutter%20%2B%20GoRouter%20%2B%20Riverpod-02569B?logo=flutter)](https://flutter.dev)
[![Backend](https://img.shields.io/badge/Backend-Supabase%20PostgreSQL%20%2B%20PostGIS-3ECF8E?logo=supabase)](https://supabase.com)
[![Serverless](https://img.shields.io/badge/Serverless-Vercel%20Node.js%2022-000000?logo=vercel)](https://vercel.com)
[![Voice AI](https://img.shields.io/badge/Voice%20AI-Twilio%20%2B%20Gemini%20TTS%20%2F%20NLU-F22F46?logo=twilio)](https://www.twilio.com)
[![WhatsApp](https://img.shields.io/badge/WhatsApp-Meta%20Cloud%20API%20v19.0-25D366?logo=whatsapp)](https://developers.facebook.com)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![License: Apache 2.0 Option](https://img.shields.io/badge/Dual--License-MIT%20OR%20Apache--2.0-blue.svg)](LICENSING.md)
[![Docs License: CC BY 4.0](https://img.shields.io/badge/Docs%20License-CC%20BY%204.0-lightgrey.svg)](LICENSING.md)
[![DCO 1.1](https://img.shields.io/badge/DCO-1.1%20Signed--off--by-orange.svg)](DCO.md)
[![Map Data: ODbL 1.0](https://img.shields.io/badge/OSM%20Data-ODbL%201.0-7ebc6f.svg)](THIRD_PARTY_LICENSES.md)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](CONTRIBUTING.md)
[![Contributor Covenant](https://img.shields.io/badge/Contributor%20Covenant-2.1-4baaaa.svg)](CODE_OF_CONDUCT.md)
[![AGENTS.md](https://img.shields.io/badge/AI%20Agents-AGENTS.md-blueviolet.svg)](AGENTS.md)
[![Security Policy](https://img.shields.io/badge/Security-DPDP%202023%20%26%20Policy-red.svg)](SECURITY.md)

> **Purpose & Scope:** This README is the complete technical blueprint and user-decision manual for **BloodNorms**. Every route, button label, toggle switch, validation rule, "what happens when user selects X vs Y" branch, WhatsApp interactive payload ID, Voice AI turn state, Geo/Overpass fallback, self-request guard, and SQL migration (`0001`–`0024`) documented below is verified directly against the repository source files.

---

## 📑 Table of Contents

1. [System Topology, Live Endpoints & Hosting Config](#1-system-topology-live-endpoints--hosting-config)
2. [Core Domain Rules & Clinical Constants (`AppConstants`)](#2-core-domain-rules--clinical-constants-appconstants)
3. [App Entry & Home Hub (`/`) Decision Tree](#3-app-entry--home-hub--decision-tree)
4. [Emergency Blood Requester Journey (`/group` → `/live/:id` & `/b`)](#4-emergency-blood-requester-journey-group--liveid--b)
5. [Volunteer Donor Journey (`/donor/onboarding`, `/donor`, `/donor/ticket/:id`)](#5-volunteer-donor-journey-donoronboarding-donor-donorticketid)
6. [Blood Bank Staff Console (`/bank`)](#6-blood-bank-staff-console-bank)
7. [Executive Admin Command Center (`/admin`)](#7-executive-admin-command-center-admin)
8. [WhatsApp AI Concierge & Complete State Machine (`api/webhook.js`)](#8-whatsapp-ai-concierge--complete-state-machine-apiwebhookjs)
9. [Low-Latency Multilingual Voice AI Engine (`api/voice-inbound.js` & `api/voice-donor-outbound.js`)](#9-low-latency-multilingual-voice-ai-engine-apivoice-inboundjs--apivoice-donor-outboundjs)
10. [Dual-Channel Dispatch, Cross-Channel Sync & 4-Layer Self-Request Guard (`api/donor-dispatch.js`)](#10-dual-channel-dispatch-cross-channel-sync--4-layer-self-request-guard-apidonor-dispatchjs)
11. [Pan-India Geolocation & OpenStreetMap Overpass Discovery (`api/_lib/geo.js`)](#11-pan-india-geolocation--openstreetmap-overpass-discovery-api_libgeojs)
12. [Complete Supabase Schema, All 24 Migrations (`0001`–`0024`) & RPC Catalog](#12-complete-supabase-schema-all-24-migrations-00010024--rpc-catalog)
13. [Environment Variables, Twilio & Meta Dashboard Webhooks & CI/Deploy](#13-environment-variables-twilio--meta-dashboard-webhooks--cideploy)
14. [Repository Structure & Local Verification Commands](#14-repository-structure--local-verification-commands)
15. [Open-Source Governance & Community Collaboration (`GOVERNANCE.md` & `SUPPORT.md`)](#15-open-source-governance--community-collaboration-governancemd--supportmd)
16. [Contributor Guide & Local Open-Source Setup (`CONTRIBUTING.md`)](#16-contributor-guide--local-open-source-setup-contributingmd)
17. [AI Coding Agents & Multi-Agent Rules (`AGENTS.md`)](#17-ai-coding-agents--multi-agent-rules-agentsmd)
18. [Code of Conduct & Security Disclosure (`CODE_OF_CONDUCT.md` & `SECURITY.md`)](#18-code-of-conduct--security-disclosure-code_of_conductmd--securitymd)
19. [MIT License & Open-Data Attribution (`LICENSE`)](#19-mit-license--open-data-attribution-license)

---

## 1. System Topology, Live Endpoints & Hosting Config

BloodNorms coordinates four interfaces over a single **Supabase PostgreSQL + PostGIS** backend and **7 Vercel Node.js serverless routes**:

```mermaid
flowchart TB
    subgraph Clients["Client Interfaces"]
        W["Flutter Web / Mobile App\n(GoRouter + Riverpod)"]
        WA_U["WhatsApp User\n+91 90524 93747"]
        CALL_U["Phone Caller / Donor\n+1 570 388 1774"]
    end

    subgraph Edge["Vercel Serverless API (/api)"]
        WH["/api/webhook\n(Meta WhatsApp Gateway)"]
        VI["/api/voice-inbound\n(Inbound Call AI + GET /?tts=1 WAV)"]
        VO["/api/voice-donor-outbound\n(Outbound Donor Alert AI)"]
        DD["/api/donor-dispatch\n(Dual Fanout + Cross-Sync + Stop)"]
        EC["/api/emergency-concierge\n(Request + Geocode + Overpass Proxy)"]
    end

    subgraph AI_Geo["External AI, Telecom & Maps"]
        GEM["Google Gemini\nNLU: gemini-3.5-flash-lite (~0.7–1.8s)\nTTS: gemini-3.8-flash-lite-tts (Aoede WAV)\n(+ gemini-flash-lite-latest & OpenRouter fallback)"]
        META["Meta WhatsApp Cloud API\n(Graph v19.0)"]
        TW["Twilio Programmable Voice\n(STT + Hints + REST Call Cancel)"]
        OSM["OpenStreetMap\nNominatim + Overpass Primary & Kumi Mirror"]
    end

    subgraph DB["Supabase Backend (PostgreSQL + PostGIS)"]
        PG["Tables, RLS, Security-Definer RPCs\n00_master_schema.sql + 0001..0024"]
        RT["Supabase Realtime Publication\n(requests, request_contacts, bank_stock)"]
    end

    W -->|"supabase_flutter"| PG
    W <-->|"WebSockets"| RT
    W -->|"POST dispatch / widen / stop / sync_accept"| DD
    W -->|"GET geocode / nearby_banks"| EC

    WA_U <--> META
    META <-->|"GET verify / POST msgs & statuses"| WH
    WH --> DD
    WH --> EC

    CALL_U <--> TW
    TW <-->|"TwiML + SpeechResult"| VI
    TW <-->|"TwiML + SpeechResult"| VO
    VI --> EC
    VO --> DD

    DD -->|"Parallel Meta + warmTts + Calls API"| META
    DD -->|"Create & cancel/complete calls"| TW
    EC --> OSM
    VI & VO --> GEM
    DD & WH & VI & VO & EC --> PG
```

### Live Endpoints & Hosting Mechanics
- **Web App & API Origin (`AppConstants.defaultApiBaseUrl`):** `https://bloodnorms.vercel.app` (overridable via `--dart-define=BLOODNORMS_API_URL` or runtime `dotenv`).
- **SPA Rewrite (`vercel.json`):** `cleanUrls: false`; rewrites `"/((?!api/).*)"` → `"/index.html"`, leaving all `/api/*` endpoints bypassing the SPA fallback.
- **Upload Exclusions (`.vercelignore`):** Excludes `.dart_tool`, `.git`, `.github`, `.idea`, `.vscode`, `android`, `ios`, `linux`, `macos`, `windows`, `build`, `lib`, `web`, `test`, `qa`, `supabase`, `docs`, `public/vercel.json`, `public/.vercel`, and `*.md` so Vercel deploys only prebuilt `public/` assets and `api/` functions.
- **Supabase Project (`defaultSupabaseUrl`):** `https://ixrborkhofxlxbedpang.supabase.co`.
- **Official WhatsApp Business Number (`whatsappBotPhone`):** `+91 90524 93747` (`'919052493747'`).
- **Twilio Voice AI Number (`twilioVoicePhone`):** `+1 570 388 1774` (`'+15703881774'`).
- **24/7 Emergency Support Helpline (`supportPhone`):** `+91 98494 97911` (`'+919849497911'`).
- **National Ambulance (`ambulanceEmergency`):** `'108'`.

---

## 2. Core Domain Rules & Clinical Constants (`AppConstants`)

Defined in [`lib/shared/constants/app_constants.dart`](lib/shared/constants/app_constants.dart), `blood_groups.dart`, `rings.dart`, and mirrored in `api/`:

### 2.1 Clinical Eligibility & No-Cooldown Policy
| Constant / Rule | Code Value | Practical Behavior Across Channels |
|---|---|---|
| `minDonorAge` / `maxDonorAge` | `18` / `65` | Enforced in Web Donor Wizard (Stage 3), WhatsApp (`donor_age`), and Voice AI (`donor_age`). Outside `18–65` cannot activate. |
| `minDonorWeightKg` | `45.0` kg | Weight `< 45 kg` blocks activation with NBTC notice. UI notes `45–55 kg` donors donate `350 ml`; `> 55 kg` donors donate `450 ml`. |
| `maleCoolingMonths` / `femaleCoolingMonths` | `0` / `0` | **Zero post-acceptance waiting ban.** Previously accepted donors continue seeing new requests in App, WhatsApp, and Voice calls. |
| `minHoursBetweenRequests` | `0` | No inter-request lockout timer. |
| `maxRequestsIn7Days` / `defaultMonthlyCap` | `999` / `999` | Active volunteers can respond consecutively without systemic throttling. |
| `contactMultiplier` / `maxContactsPerRequest` | `3` / `30` | Flutter dispatch multiplier and per-request cap. |
| `maxRequestsPerDay` (BR-16) | `3` | Daily requester quota tracked alongside Admin Requester Shield risk scoring (`0–100`). |
| India Lat / Lng Bounds | `6.0..38.0` / `68.0..98.0` | Valid Pan-India coordinate boundaries. |
| `defaultLat` / `defaultLng` | `20.5937` / `78.9629` | National centroid placeholder ONLY before GPS/search; treated as unresolved so blood bank & donor queries never snap to fake cities. |

### 2.2 Blood Compatibility Matrix (`BloodGroup.canDonateTo`)

| Donor Group | Recipients Matched When `allow_compatible = true` | Recipients Matched When `allow_compatible = false` |
|---|---|---|
| `O-` | **All 8 groups** (`O-`, `O+`, `A-`, `A+`, `B-`, `B+`, `AB-`, `AB+`) | `O-` only |
| `O+` | `O+`, `A+`, `B+`, `AB+` | `O+` only |
| `A-` | `A-`, `A+`, `AB-`, `AB+` | `A-` only |
| `A+` | `A+`, `AB+` | `A+` only |
| `B-` | `B-`, `B+`, `AB-`, `AB+` | `B-` only |
| `B+` | `B+`, `AB+` | `B+` only |
| `AB-` | `AB-`, `AB+` | `AB-` only |
| `AB+` | `AB+` | `AB+` only |

> **Compatibility Default Difference:** `RequestFlowState.allowCompatible` initializes to `false` in `request_flow_provider.dart` (toggled ON/OFF by the requester on `/details`), while `createBloodRequest()` on WhatsApp & Voice AI (`emergency-concierge.js`) defaults `allow_compatible: true`.

### 2.3 Concentric Search Rings, Gates & Wave Timing (`SearchRings`)
- **Ring Progression (km):** `0.5, 1.0, 2.0, 3.0, 5.0, 10.0, 15.0, 20.0, 30.0, 40.0, 50.0, 70.0, 90.0, 100.0`
- **Telephony Gate Rings (`gateRingsKm`):** `70.0`, `90.0`, `100.0` km
- **Wave Durations:** `now` → `3 min` · `within_6h` → `8 min` · `within_24h` → `20 min` · `planned` → `60 min`
- **Serverless Initial Wave (`donor-dispatch.js`):** Starts requests at `current_ring_km = 30.0` km, `WAVE_FANOUT_LIMIT = 5` donors per dispatch wave, `MAX_ACTIVE_DONORS_TARGET = 3` confirmed donors.

---

## 3. App Entry & Home Hub (`/`) Decision Tree

### 3.1 Initialization, Branding Assets & Bundle Secret Safety
1. `lib/main.dart` runs `WidgetsFlutterBinding.ensureInitialized()`, loads `.env` **only** when compiled with `--dart-define=USE_DOTENV=true`, and initializes `SupabaseService`.
2. `pubspec.yaml` registers **only** the single branding image asset `assets/branding/EMGNCY.png` (originally placed at `public/assets/EMGNCY.png`) under `assets:` — `.env` is strictly excluded from Flutter asset bundling, and stale `public/assets/assets/` files are excluded in `.vercelignore`. Server secrets live exclusively in root `.env` (gitignored) and Vercel Environment Variables.
3. **In-App & Launch Logo Architecture (`EMGNCY`):** The `EMGNCY` mark is used exclusively **inside the app & launch metadata** (and not embedded outside the app in markdown docs):
   - **Web Favicon, Launch Splash & PWA (`web/index.html`, `web/manifest.json`, `web/favicon.png`, `web/icons/`):** Browser tab favicon (`32x32`), instant `#emgncy-launch-splash` screen while Flutter initializes, Apple touch icon, and PWA home-screen / maskable launch icons (`192x192`, `512x512`, theme `#E53935`).
   - **In-App Flutter UI (`AppBrandLogo` via `AppConstants.brandLogoAsset`):** Rendered inside `HomeTopBar`, `HomeNavigationDrawer`, and `AdminSidebarHeader`.
   - **Mobile Native Launchers & Splash (`android/`, `ios/`):** Android `mipmap-*` launcher icons + `@drawable/launch_logo` launch screen, and full iOS `AppIcon.appiconset` + `LaunchImage.imageset`.
4. `BloodNormsApp` enforces `ThemeMode.light`, wraps all screens in `ConnectivityBanner`, and loads `AppLocalizations` (`en`, `hi`, `te`).

### 3.2 Complete GoRouter Route Map (`lib/app/router.dart`)
| Route Path | Screen Class | Parameters & Deep-Link Behavior |
|---|---|---|
| `/` | `HomeScreen` | Live platform stats + resumes active emergency card if `'active_request_id'` saved in `SharedPreferences` |
| `/group` | `BloodGroupScreen` | Step 1 of emergency request |
| `/units` | `UnitsUrgencyScreen` | Step 2 of emergency request |
| `/location` | `LocationPickerScreen` | Step 3 (auto-triggers GPS if still at centroid `20.5937, 78.9629`) |
| `/banks` | `BanksListScreen` | Step 4; accepts `?lat=&lng=&place=&bg=` |
| `/details` | `RequestDetailsScreen` | Step 5 |
| `/review` | `ReviewSendScreen` | Step 6 |
| `/live/:id`, `/track/:id`, `/r/:id` | `LiveTrackingScreen(requestId)` | Step 7; real-time radar/map tracking shared via WhatsApp & Voice SMS links |
| `/b` | `PublicBanksScreen` | Public Pan-India blood bank finder; accepts `?lat=&lng=&place=&bg=` |
| `/donor` | `DonorHomeScreen(initialTab: 0)` | Supports `?donorId=<uuid>` deep-link hydration into `SharedPreferences` |
| `/donor/alerts` | `DonorHomeScreen(initialTab: 1)` | Active compatible requests & pass history |
| `/donor/camps` | `DonorHomeScreen(initialTab: 2)` | District & radius blood camps directory |
| `/donor/profile` | `DonorHomeScreen(initialTab: 3)` | Location/travel prefs, milestone certificates & DPDP rights |
| `/donor/onboarding` | `DonorOnboardingScreen` | 8-stage donor wizard (Stages `0..7`) |
| `/donor/ticket/:id` | `DonorTicketScreen(requestId)` | Official 6-digit Donor Pass + real-time cancellation listener |
| `/bank` | `BankConsoleScreen` | 5-tab Partner Blood Bank staff console |
| `/admin` | `AdminConsoleScreen` | Multi-group Executive Admin Command Center |
| `*` | `NotFoundScreen` | Clean 404 fallback |

### 3.3 `HomeScreen` (`/`) Interactive Options & Consequences

```mermaid
flowchart TD
    Load["HomeScreen Mounts (/)"] --> CheckId{"SharedPreferences has\n'active_request_id'?"}
    CheckId -->|No| NormalCards["Render HeroCard + Assist + ActionCards"]
    CheckId -->|Yes| Fetch["Load request row + Realtime stream"]
    Fetch --> IsSearching{"status == 'searching'?"}
    IsSearching -->|Yes| ActiveCard["Render ActiveEmergencyCard\n(blood_group, hospital_name, contacted, accepted, current_ring_km)"]
    IsSearching -->|No| ClosedBanner["Render ClosedRequestBanner\n('Dismiss' clears 'active_request_id')"]

    ActiveCard -->|Tap card / View Live Map| GoLive["Navigate -> /live/:id"]
    ActiveCard -->|Tap Stop| StopModal["showStopEmergencySearchDialog:\n• 'Keep Searching' -> dismiss\n• 'Stop' -> closeRequest('cancelled_by_requester', status:'cancelled') + clearActiveRequestId() + red SnackBar"]

    NormalCards & ActiveCard -->|Tap 'Find Blood Now' on HeroCard| Conflict{"_activeRequest['status']\n== 'searching'?"}
    Conflict -->|Yes| ConflictModal["showActiveRequestConflictDialog:\n• 'VIEW ACTIVE' -> /live/:id\n• 'START NEW' -> globalRequestFlow.reset() -> /group"]
    Conflict -->|No| GoGroup["Navigate -> /group"]
```

- **Top Bar Drawer (`≡` → `HomeNavigationDrawer`):**
  - **SERVICES section:** *Request Blood* (`/group`), *Become a Donor* (`/donor`), *Blood Banks Directory* (`/b`), *Donation Camps* (`/donor/camps`), *My Donor Pass* (`/donor/profile`).
  - **MANAGEMENT / STAFF section:** *Blood Bank Console* (`/bank`), *Super Admin Console* (`/admin`).
- **Language Button (`showLanguagePickerModal`):** Switches app locale between **`English`** (`en`), **`తెలుగు (Telugu)`** (`te`), and **`हिंदी (Hindi)`** (`hi`).
- **Immediate Assistance Row (`ImmediateAssistanceRow`):**
  - **`WhatsApp` Card:** Launches `https://wa.me/919052493747?text=Hi`; if launching fails on the platform, opens `WhatsAppAssistant` modal displaying `+91 90524 93747` and `+91 98494 97911`.
  - **`Call Helpline` Card (`showHelplineCallDialog`):** Offers two action buttons:
    - **`Call 108`** → invokes `tel:108` (National Emergency Ambulance).
    - **Helpline button** → invokes `tel:+919849497911` (BloodNorms 24/7 Emergency Helpline).
- **Action Cards Row (`ActionCardsRow`):**
  - **`Become a Donor`:** Checks `'current_donor_id'` in `SharedPreferences` — if non-empty routes to `/donor`, else `/donor/onboarding`.
  - **`Find Blood Camps`:** Routes directly to `/donor/camps`.

---

## 4. Emergency Blood Requester Journey (`/group` → `/live/:id` & `/b`)

### Step 1 — Blood Group (`/group` · `BloodGroupScreen`)
- **8 `BloodGroupTile` buttons** (`A+`, `A-`, `B+`, `B-`, `AB+`, `AB-`, `O+`, `O-`): Tapping selects the group, stores it in `globalRequestFlow.setBloodGroup(bg)`, and enables **`Continue`** → pushes `/units`.
- **`Don't know the group?` card (`showBloodGroupHelpSheet`):** Explains exact group is needed to alert live donors, giving two choices:
  - **`Search Blood Banks Now`** → navigates to `/b`.
  - **`Back`** → closes bottom sheet.

### Step 2 — Units, Urgency & Component (`/units` · `UnitsUrgencyScreen`)
- **Units (`QuantityStepper`):** `+` / `-` clamped between **`1`** and **`10`**.
- **Urgency (`SegmentedPicker`):** **`NOW`** (`RequestUrgencyLevel.now`), **`6 HOURS`** (`within6h`), **`24 HOURS`** (`within24h`).
- **Blood Component (`showBloodComponentPickerSheet`):** **`Whole blood`**, **`Red cells`**, **`Platelets`**, or **`Plasma`**.
- **`Continue`** → pushes `/location`.

### Step 3 — Location Picker (`/location` · `LocationPickerScreen`)
- **Auto GPS on Init:** If coordinates equal centroid `(20.5937, 78.9629)`, calls `_useMyLocation()` once mounted.
- **4 Input Methods:**
  1. **Search Box (`Search hospital, city, area, or 6-digit pincode`):** Calls `LocationService.searchPlace(clean)`:
     - 6-digit Indian pincode queries Nominatim postal endpoint; other text queries Nominatim `countrycodes=in`; falls back transparently to `/api/emergency-concierge?action=geocode&q=...` if CORS/network fails.
     - Unmatched input triggers SnackBar `'No exact match found for "<query>". Try adding city or pincode.'` without spoofing any city.
  2. **8 Quick City Chips:** `Hyderabad` (`17.3850, 78.4867`), `Bengaluru`, `Chennai`, `Mumbai`, `Delhi`, `Visakhapatnam`, `Vijayawada`, `Rajahmundry` → moves map to zoom `12.5`.
  3. **Tap Map (`LocationMapView`):** Drops red beacon at tapped `(lat, lng)` and calls `LocationService.reverseGeocode`.
  4. **`Use My Location` GPS button:** Requests `Geolocator` permission, moves map to zoom `14.0`, and reverse-geocodes coordinates.
- **`LocationConfirmBottomBar` (`Continue`)** → pushes `/banks`.

### Step 4 — Nearby Blood Banks (`/banks` · `BanksListScreen` & `/b` · `PublicBanksScreen`)
- **Discovery Engine (`BloodBankService.getNearestBanks`):** Rejects national centroid (`±0.001` around `20.5937, 78.9629`), strictly caps results `<= 100.0 km`, and cascades through:
  1. `find_nearby_banks_with_stock` RPC (`50.0 km`, verified `<= 100 km`)
  2. `nearest_banks` RPC (`100.0 km`)
  3. Direct `blood_banks` table Haversine filter (`<= 100 km`)
  4. Live **OpenStreetMap Overpass API** (`LocationService.findExternalBloodBanksNearby` → `/api/emergency-concierge?action=nearby_banks` → Overpass primary + Kumi mirror + Nominatim viewbox fallback) whenever no verified partner bank exists within `25 km`.
- **Interactive UI Choices:**
  - Tap any bank marker (`Icons.local_hospital_rounded`) on `FlutterMap` or any `BankInventoryCard` to highlight (`_selectedBankIndex`).
  - Tap **`Call`** on a bank card to dial `tel:<phone>`.
  - On `/banks`, tapping **`Search Verified Donors`** pre-fills `globalRequestFlow.setHospitalDetails(name: bank.name, area: bank.city)` if a card was selected and `hospitalName` is empty, then pushes `/details`.
  - On `/b`, bottom bar offers **`Need Blood`** (`/group`) and **`WhatsApp`** (`wa.me/919052493747?text=Hi`).

### Step 5 — Patient & Contact Details (`/details` · `RequestDetailsScreen` + `RequestDetailsForm`)
- **Inputs & Choices:**
  1. **Hospital Name** (*Required*) — displays pre-filled hospital/area plus horizontally scrollable quick-fill chips of nearby banks (`_nearbyHospitalChips`).
  2. **Patient First Name** (*Required*).
  3. **Your Mobile Number** (*Required*, normalized `+91` when 10 digits, validated `>= 10` digits).
  4. **`Allow Compatible Blood Groups` Switch** — controls `allow_compatible` in Supabase & radar filtering.
  5. **Optional Note for Donors** — saved to `requests.message_text` only when non-empty.
- Invalid submit shows floating SnackBar error; **`Continue to Review`** saves to `globalRequestFlow` and pushes `/review`.

### Step 6 — Review & Broadcast (`/review` · `ReviewSendScreen`)
- `ReviewSummaryCard` shows full breakdown + `safety.notice`.
- Tapping **`Send Alert`**:
  1. Guards required fields (`hospitalName`, `patientFirstName`, `requesterPhone`).
  2. Resolves unresolved centroid via `LocationService.searchPlace` if possible.
  3. Inserts `requests` (`status: 'searching'`, `current_ring_km: 30.0`, `origin: 'web'`).
  4. Calls Supabase `dispatch_request_to_donors` (when signed in) AND `POST /api/donor-dispatch` (`BackendDispatchClient.triggerDispatch(reqId, radiusKm: 30.0)`) under `service_role`.
  5. Saves `'active_request_id'` in `SharedPreferences` and navigates (`context.go`) to `/live/$reqId`.
  - **On Failure:** Opens `Broadcast Error` `AlertDialog` with exact exception string and **`Retry`** button.

### Step 7 — Live Tracking Radar & Map (`/live/:id`, `/track/:id`, `/r/:id`)
Orchestrated by `LiveTrackingController`:
- **Combined Donor Feed (`_loadCombinedDonors`):**
  - Streams `requests` and `request_contacts` via Supabase Realtime.
  - Merges `getRequestContacts(requestId, excludePhone: _requesterPhone)` + `findNearbyDonors(..., radiusKm: max(currentRingKm, 30.0), excludePhone: _requesterPhone, redactPhone: true)`.
  - Excludes declined/ineligible/cancelled rows (`isDeclined`), excludes any donor matching requester's phone (`PhoneUtils.isSamePhone`), deduplicates by `donorId`, and sorts accepted donors first, then waiting nearby donors by ETA.
- **View Mode Toggle (`LiveTrackingStatusHeader`):**
  - **`Map View` (`LiveTrackingMapView`):**
    - Center red pulsing beacon = hospital/emergency coordinates.
    - White circle + red hospital icon = real nearby OSM/Partner banks (tap selects bank).
    - **Waiting Donors (`!d.isAccepted`):** Grey muted circle + person icon at **`Opacity(0.45)`** (`width: 26`, tooltip `'Name (BG) · Dist — Waiting to accept'`); tapping triggers `showDonorPrivacyNotice` (phone hidden).
    - **Accepted Donors (`d.isAccepted`):** Emerald green `#10B981` circle (`width: 32`, white border `2.5`, tooltip `'Name (BG) · Dist — Confirmed'`); tapping calls donor.
    - **Top Floating Callout Pill:** `"<Name> accepted your request"` / `"X of Y accepted"` OR `"N matching donor(s) nearby · awaiting response"`.
  - **`Radar View`:** Animated radar visualization scaled to ring radius.
- **Donor Cards (`LiveTrackingDonorsSection` + `LiveTrackingDonorCard`):**
  - Header shows `"$bloodGroup and compatible · X confirmed, Y awaiting response"`, badge `"$totalMatched nearby"`, and `"agreed/need"`.
  - **Confirmed Cards:** Pure white card, green `#10B981` border, `Confirmed` badge, Name, Blood Group, Distance (`km`), Age, Gender, and **3 buttons**: **`Share`** (copies to clipboard), **`Call`** (`tel:` or dialog fallback), **`WhatsApp`** (`https://wa.me/...`, shows SnackBar `'Donor phone will be shared once confirmed.'` if phone empty).
  - **Waiting Cards:** Sub-header **`Matching donors nearby (N) — shown faded until accepted`** at **`Opacity(0.48)`**, showing **Name**, **Blood Group**, **Distance (`km from hospital`)**, Age/Gender, and **`Waiting to accept`** pill (`phoneRevealed: false`).
  - **Footer Progress:** When `agreed >= 3 || agreed >= needUnits`, displays `"X Donors Confirmed · Search Complete"`; otherwise pulsing 3-dot `"Waiting for more, please be patient"`.
- **Bottom Action Bar (`LiveTrackingBottomBar`):**
  - Closed request (`status == 'cancelled' || 'fulfilled'`): **`Return to Home`** (`/`).
  - Active request:
    - **`Got Blood` → `showGotBloodSheet`** (4 buttons):
      1. **`Found stock at blood bank (+3 trust)`** → `closeRequest(outcome: 'Found stock at bank')` → `showRequestCompletedDialog`.
      2. **`Connected with donor via BloodNorms`** → opens 6-digit keypad (`showLiveTrackingCodeSheet`) → `confirmBankDonation(code)` RPC → `showDonationConfirmedDialog`.
      3. **`Bank stock was incorrect (-8 trust)`** → `closeRequest(outcome: 'Bank stock was missing')` → `showRequestCompletedDialog`.
      4. **`Cancel`** → dismisses sheet.
    - **`Stop` → `showStopSearchDialog`**:
      - **`Keep Searching`** → closes dialog.
      - **`Stop Search`** → cancels request (`outcome: 'stopped_by_requester'`, `status: 'cancelled'`), updates `request_contacts` to `'cancelled'`, fires `BackendDispatchClient.triggerStop` to end active Twilio calls.

---

## 5. Volunteer Donor Journey (`/donor/onboarding`, `/donor`, `/donor/ticket/:id`)

### 5.1 Entry Gate (`DonorHomeScreen`)
Reads `'current_donor_id'` from `SharedPreferences` (or accepts `?donorId=<uuid>` from WhatsApp/Voice pass links and stores it locally). If empty, redirects immediately to `/donor/onboarding`.

### 5.2 Complete 8-Stage Onboarding Wizard (`/donor/onboarding` · `DonorOnboardingScreen`)

| Stage | Title | Exact Fields & User Choices | Exact Validation & Branching Logic |
|---|---|---|---|
| **0** | `Mobile Verification` | `+91` Mobile Number field | Must be `>= 10` digits. Calls `findDonorByPhone(phone)` — if existing profile found (e.g., created via WhatsApp or Voice AI), opens **`Existing Donor Found`** dialog: **`Open Donor Portal`** (saves `'current_donor_id'` & navigates `/donor`) vs **`Register New`** (continues wizard). |
| **1** | `Email Registration` | Optional email field | Blank allowed; used for digital certificates & milestones. |
| **2** | `Donor Charter & Consents` | **6 Switches** + **`Agree All` toggle pill**:<br>1. `WhatsApp Emergency Triage`<br>2. `Privacy Shield & Contact Reveal`<br>3. `100% Free & Voluntary`<br>4. `Attending Doctor Check`<br>5. `Age (18–65) & Weight (≥45 kg)`<br>6. `Right to Pause or Erasure` (DPDP 2023) | **All 6 required**; unchecked shows `'Please review and accept all donor terms to continue.'` |
| **3** | `Basic Profile & Weight` | **Full Name**, **Gender** (`Male`, `Female`, `Other`), **Age** (default `25`), **Weight (kg)** | Name non-empty; Age must be `18..65`; Weight must be `>= 45 kg`. **Selected Gender controls Stage 5 question count.** |
| **4** | `Blood Group Selection` | **8 blood group pills** (`O+` default) + **Platelets (Apheresis) Switch** (default ON) | Requires non-null Blood Group. |
| **5** | `Health Quick-Check` | **Interactive checklist** (tap row to flag/unflag) + badge (`N checks · All clear` / `N flagged (paused)`) + **`None Apply — I Am Healthy & Fit`** shortcut:<br>0. `Fever, persistent cough, or active cold today`<br>1. `Acute illness in last 4 weeks (jaundice, malaria, dengue, typhoid)`<br>2. `Currently taking antibiotics or steroids`<br>3. `Vaccination in past 4 weeks, or major surgery/dental work in 6 months`<br>4. `Tattoo, body piercing, or acupuncture in past 6 months`<br>5. `Alcohol consumed in the past 24 hours`<br>6. *(Female only, `femaleOnly: true`)* `Currently pregnant or breastfeeding an infant`<br>7. `Heart, kidney, epilepsy, or bleeding disorder, or high-risk endemic travel` | **Males / Other see 7 items; Females see 8 items** (pregnancy/nursing strictly hidden for males). Leaving **0 flagged** sets `healthClear = true` (`state: 'active'`); flagging **any item** permits saving with **`healthClear = false`, `isAway = true`, `state: 'paused'`** so alerts stay paused until cleared. |
| **6** | `Location & Travel Range` | **`Use GPS`** button, **City / Town** input + **8 quick chips** (`Visakhapatnam`, `Vijayawada`, `Rajahmundry`, `Hyderabad`, `Bengaluru`, `Chennai`, `Mumbai`, `Delhi`), **Area / Locality**, **Max Radius** chips (`3, 5, 10, 25, 50, 100 km`, default `10`) | Requires City or GPS. Resolves GPS or geocodes `area, city`, calls `DonorOnboardingService.registerAndPersist()` (`donors` + `donor_location`), stores `SharedPreferences`. |
| **7** | `Donor Activation` | Shows Blood Group, Base City, Radius & `YOU ARE ACTIVE!` celebration card | Final CTA navigates to `/donor`. |

### 5.3 Donor Portal Tabs (`/donor`, `/donor/alerts`, `/donor/camps`, `/donor/profile`)

- **Tab 0 — Home (`DonorHomeTabView`):**
  - **Availability Switch (`DonorStatusAvailabilityCard`):** Switching OFF opens `showDonorPauseSheet` with **`Pause for 7 days`**, **`Pause for 30 days`**, and **`CANCEL`** (note: selecting either duration invokes `onToggleAvailability(false)` -> sets `donors.state = 'paused'`). Switching ON restores `active`.
  - Displays impact milestone badges and shortcut card to active Donor Pass (`/donor/ticket/:id`) or Emergency Alerts tab.
- **Tab 1 — Emergency Alerts (`DonorAlertsScreen` + `DonorAlertService`):**
  - **Filtering Rules (`getDonorAlerts`):**
    1. Queries up to `30` `requests` with `status = 'searching'`.
    2. Excludes request IDs where `request_contacts` for this donor already has status in `['accepted', 'on_the_way', 'arrived', 'donated', 'declined', 'ineligible']`. **Zero 90-day waiting lockout after prior donations/acceptances.**
    3. **Self-Request Guard:** Collects `excludePhone`, `donors.phone`, and `donors.whatsapp_number`, and skips any request where `PhoneUtils.isSamePhone(requester_phone, donorPhone)` is `true`.
    4. Checks `donorBg.canDonateTo(reqBg)` and Haversine distance `<= max(maxRadiusKm ?? 50.0, 50.0)` km, sorting nearest-first (up to `15` cards).
  - **Card Choices (`acceptDonorAlert`):**
    - **`Accept`:** Re-verifies request phone != donor `phone`/`whatsapp_number`; generates random 6-digit `donation_code` (or reuses existing row); sets `status = 'accepted', final_status = 'accepted', confirmed_channel = 'app'`; increments `requests.donors_accepted`; calls `BackendDispatchClient.triggerAcceptSync(requestId, donorId)` (which cancels ringing calls & notifies requester on WhatsApp); pushes `/donor/ticket/$requestId`.
    - **`Decline`:** Dismisses card.
  - **Past History Section:** Lists verified `donations` and historical `request_contacts` passes below.
- **Active Donor Pass (`/donor/ticket/:id` · `DonorTicketScreen`):**
  - Streams `streamRequest(requestId)`.
  - If `status == 'cancelled'`, displays red `DonorCancelledBanner` (*"REQUEST CANCELLED BY REQUESTER"* + `outcomeReason`), stamps `PASS CANCELLED`, and replaces actions with **`Back to Emergency Alerts`** (`/donor/alerts`).
  - While active, renders **`OFFICIAL DONOR PASS`** (`DonorPassCard`) with 6-digit verification code, blood group badge, hospital/area/ward, requester details, **`Call Requester`** (`tel:` or `Contact Requester` dialog fallback), and **`Navigate in Maps`** (launches Google Maps query `hospitalName hospitalArea`).
- **Tab 2 — Blood Camps (`DonorCampsScreen`):**
  - **Banner & Filters:** Shows amber `"Away / Out of Town"` warning banner if `isAway == true`; **`CURRENT REGION`** button opens `showDonorCampsCitySheet` (`'🌐 All Regions'` + regional cities); radius selector filters by Haversine distance (`100 km` default).
  - **Camp Card Actions:** **`Join / Registered`** RSVP (`joinCamp`), **`Directions`** sheet, and empty-state **`View All`** reset.
- **Tab 3 — Profile & DPDP Privacy (`DonorProfileScreen`):**
  - **`Location & Alert Preferences` (`showDonorProfileLocationSheet`):** City/Town input + **10 quick chips** (`Hyderabad`, `Bengaluru`, `Chennai`, `Mumbai`, `Delhi`, `Visakhapatnam`, `Vijayawada`, `Rajahmundry`, `Tirupati`, `Pune`), Area/Neighborhood input, Radius chips (`3, 5, 10, 15, 25, 50 km`), **`Out of station` Switch** (`isAway`), and **`SAVE PREFERENCES`** → `updateDonorLocationPreferences` (re-geocodes & syncs `donors` + `donor_location`).
  - **`Update Registration Details`:** Routes to `/donor/onboarding`.
  - **Milestone Ladder (`DonorMilestoneService`):**
    - `1` donation → 🥉 **`Bronze Hero`** (`bronze_hero`)
    - `3` donations → 🥈 **`Silver Guardian`** (`silver_guardian`)
    - `5` donations → 🥇 **`Gold Lifesaver`** (`gold_lifesaver`)
    - `10` donations → 💎 **`Platinum Savior`** (`platinum_savior`)
    - `25+` donations → 👑 **`Centurion Lifesaver`** (`centurion`)
    - Unlocked badges expose **`View Certificate of Appreciation`** (`AP-BN-<CODE>-<HASH>`, with **`Share / Save Certificate`**).
  - **DPDP Act 2023 Rights (`donor_privacy_card.dart` & `donor_dpdp_dialogs.dart`):**
    - **`Export Data`:** Opens `Export Complete` dialog.
    - **`Delete My Account`:** Opens confirmation dialog (`Cancel` vs `Delete`) → `SupabaseService().deleteDonor(donorId)` + clears `SharedPreferences` donor keys + routes to `/`.
    - **`Sign Out`:** Clears `SharedPreferences` session without deleting DB profile and routes to `/`.

---

## 6. Blood Bank Staff Console (`/bank`)

Organized into 5 tabs (`BankConsoleScreen`):
1. **Stock (`StockTabView`):**
   - Switch active partner bank (`showBankSelectorSheet`).
   - Filter component (`SegmentedPicker`: `Whole`, `Red cells`, `Platelets`, `Plasma`).
   - Increment/decrement any of 8 blood group unit tiles (`>= 0`).
   - **`ALL SAME`** header pill OR **`Save Stock`** bottom button → invokes `bank_set_stock` RPC, logging diffs into `bank_stock_history` via trigger `bank_stock_log`.
2. **Confirm Donation (`ConfirmDonationTabView`):**
   - **6-digit `PinKeypad`:** Auto-submits when 6th digit entered → `confirmBankDonation(p_code)` RPC (`bank_confirm_donation`):
     - On success (`ok: true`): Shows `Donation Verified!` dialog, records `donations`, increments `donors.donations_count` + `trust_level = 3`, marks `request_contacts` `'donated'`, and refreshes Stock + Expected Donors.
     - On error: SnackBar `'Invalid or expired pass code'`.
   - **`Not Donated / Deferred` button:** Opens `showReasonForNotDonatingSheet` (`Medical Deferral (Doctor decision)`, `Did Not Come / Cancelled`, `Cancel`) reopening request search.
3. **Expected Donors (`ExpectedDonorsTabView`):**
   - Displays incoming donors sorted by ETA (`~min ETA` computed as `(ring_km * 8).clamp(10, 45)`).
   - **Privacy Rule BR-24:** Displays **first name, blood group, ~ETA, and status pill (`ACCEPTED` / `ON THE WAY`) ONLY** — hides private phone numbers until arrival/verification.
4. **Camps (`BankCampsTabView`):**
   - **`+` / `Schedule Drive` (`showScheduleCampDialog`):** Title, Venue/Hall Name, City (**11 cities** dropdown: `Hyderabad`, `Bengaluru`, `Chennai`, `Mumbai`, `Delhi`, `Kolkata`, `Pune`, `Visakhapatnam`, `Vijayawada`, `Kakinada`, `Rajahmundry`), Locality/Area, Target Capacity (`50, 100, 150, 200, 300, 500 Units`), Target Radius (`5, 10, 15, 25 KM`) → defaults schedule `+3 days 09:00` for `6 hours` → creates geocoded `bank_camps` row.
   - **Per-Camp Actions:** **`Check-In`** (`bank_check_in_camp_attendee`), **`Roster`** (`bank_camp_signups`), **`Broadcast`** (`showBankBroadcastSheet`).
5. **More (`BankMoreTabView`):** Shows `Open 24 Hours · 7 Days`, team staff summary, Trust Score badge, and **`Exit Console`** (`/`).

---

## 7. Executive Admin Command Center (`/admin`)

Managed by `AdminConsoleController` (`AdminNavigationMixin`, `AdminBroadcastMixin`, `AdminPlatformLoader`) with sidebar navigation (`AdminSidebarNavigationTree`):

| Group | View ID | Capabilities, Controls & Governance Rules |
|---|---|---|
| **Direct Top Items** | `dashboard` | `DashboardCockpitView`: KPI cards (donors, banks, camps, spend), active crisis quick widen/close, shortcuts to Radar. |
| | `crisis_radar` | `CrisisRadarView`: Lists active `searching` requests with blood group badge, hospital, units, ring km, requester phone, **`Call`**, **`Widen (+2 km)`** (`widenRequest` + `/api/donor-dispatch` `widen`), and **`Resolve`** (`closeRequest('admin_closed')`). |
| | `needs_human` | `NeedsHumanView`: Escalated emergencies requiring manual coordinator outreach (`needs_human_cases`). |
| **Broadcast Center** | `broadcast_dispatch` | `BroadcastDispatchView`: Target City (`All` or **11 cities**), Channel (**`whatsapp`** Meta vs **`sms`** Twilio), Radius slider (`1..50 km`), **`Respect donor travel preferences`** Switch, Title & Message. **If `eligible_count > 200` without `approvalId`**, enforces **`showFourEyesApprovalDialog`** and queues in `approvals_queue`. |
| | `broadcast_audience` | `BroadcastAudienceView`: Displays `eligible_count`, `suppressed_count`, suppression reasons, and INR cost via `preview_broadcast_audience` RPC. |
| | `broadcast_history` | `BroadcastHistoryView`: Past geo-broadcast records (`regional_broadcasts`). |
| **AI Voice Studio** | `voice_simulator` | `VoiceSimulatorView`: EN/TE/HI utterance sandbox + `1–5` star ratings (`ai_eval_runs`). |
| | `voice_prompts` | `VoicePromptsView`: Clinical prompt guardrails (`ai_prompt_versions` — zero diagnostic advice, zero transcript/audio DB storage). |
| | `voice_safety` | `VoiceSafetyView`: Daily Voice Minutes meter (`60` min cap via `ai_voice_seconds_today()` + automatic keypad failover breaker). |
| **WhatsApp Comms** | `whatsapp_bot`, `whatsapp_templates`, `whatsapp_telecom` | Live connection status, runtime Meta credentials form, template preview bubbles, and INR telecom rate cards (`cost_rate_cards`). |
| **Blood Camps & Drives** | `camps_list`, `camps_create` | Inspect drives, pre-fill Broadcast Center from a camp (`selectCampForBroadcast`), or create new drives. |
| **Blood Centers & Stock** | `banks_directory`, `banks_stock` | Directory of partner blood banks + 8-group stock matrix with live `+`/`-` unit adjusters (`adjustBankStockQuick`). |
| **Donors Registry** | `donors_list`, `donors_location` | Complete donor roster, city/travel-radius distribution card, and admin pause/unpause controls. |
| **Hospitals & Shield** | `hospitals_list`, `requester_shield`, `community_partners` | Hospitals directory; **`RequesterShieldView`** shows request count + `abuse_score` (`0..100`) per phone with **`Block` / `Unblock`** toggle; Partners/NGOs directory. |
| **Governance & Desk** | `approvals_queue`, `data_exports`, `dpdp_registry` | **Four-Eyes Maker-Checker (`approvals_queue`):** `checker_id <> maker_id` enforced at DB level (`four_eyes_check`); **`DataExportsView`:** Generates CSVs using `sanitizeCsvCell` (CSV formula-injection protection) and `create_data_export` RPC (SHA-256 + `BN-EXP-...` watermark, 15m expiry, **health answers strictly excluded**; `tier_3_identifiers` requires Four-Eyes `approvalId`); **DPDP Desk:** Tracks erasure/export requests; Supports **5m TOTP Step-Up** & **2h Break-Glass** elevation. |
| **Platform Settings** | `settings_killswitch`, `settings_algorithm`, `settings_safety`, `settings_audit` | **`KillswitchSettingsView`:** Toggles `app_settings.kill_switch` pausing all outbound calls, SMS & intake; **`AlgorithmSettingsView`:** Displays Wave 1–3 (`1.5 km`, `+2.0 km`, `+2.0 km`), Max Geofence (`15.0 km`), Telephony Gates (`70, 90, 100 km`), Cooldown (`None`); **`SafetyDeskView`:** `safety_incidents`; **`AuditLogsView`:** Immutable chronological ledger protected by `trg_audit_logs_immutable`. |

---

## 8. WhatsApp AI Concierge & Complete State Machine (`api/webhook.js`)

### 8.1 Webhook Routing & Strict Precedence
- **`GET /api/webhook`:** Returns `200` `hub.challenge` when `hub.mode === 'subscribe'` and `hub.verify_token` matches `'bloodnorms_wa_verify'` or `WHATSAPP_WEBHOOK_VERIFY_TOKEN` (else `403`).
- **`POST /api/webhook`:**
  1. **Delivery Statuses (`value.statuses[0]`):** Writes status (`sent`, `delivered`, `read`, `failed`) + masked recipient phone into `message_events` (`delivery_status`).
  2. **Inbound Messages (`value.messages[0]`):**
     - **Priority 1 — `handleDonorResponse(from, message)` (`api/donor-dispatch.js`):** Intercepts donor emergency replies BEFORE opening any onboarding/concierge menu:
       - Decline regex/IDs (`btn_decline_`, `btn_not_eligible_`, `NOT AVAILABLE`, `NOT ELIGIBLE`, `DECLINE`, `CANNOT`, `DONATED RECENTLY`, `కాదు`, `नहीं`) → calls `confirmContactByChannel(..., 'declined'|'ineligible', 'whatsapp')`.
       - Eligibility regex/IDs (`btn_eligible_`, `ELIGIBLE`, `YES ELIGIBLE`, `FIT TO DONATE`, `YES I AM FIT`, `I AM FIT`, `IM FIT`) → calls `confirmContactByChannel(..., 'accepted', 'whatsapp')`.
       - Accept regex/IDs (`btn_accept_`, `CAN DONATE`, `I CAN DONATE`, `YES, I CAN`, `WANT TO DONATE`) → cancels any ringing `call_sid`, sets contact `status = 'screening'`, sends fit check (`btn_eligible_` / `btn_not_eligible_`).
     - **Priority 2 — `handleUserInteraction(message, from)` (`api/ai-responder.js`):** Uses `inbound_sessions` key `wa:+91...` with **60-minute rolling TTL**.

### 8.2 Complete State Inventory & Priority Rules (`ai-responder.js` & `donor-registration.js`)

```mermaid
stateDiagram-v2
    [*] --> opted_out: "STOP" / "ఆపండి" / "रोकें"
    opted_out --> awaiting_role: "Hi" / "START" / greeting

    [*] --> awaiting_role: Greeting or Cold Start
    awaiting_role --> donor_email: Tap "Become a Donor" (btn_role_donor) or role text
    awaiting_role --> awaiting_blood_group: Tap "Need Blood" (btn_role_need_blood) or GPS Pin
    awaiting_role --> awaiting_location: Direct blood group typed (e.g. "O+")

    state "Donor Onboarding (13 States)" as DonorFlow {
        donor_email --> donor_consents: Valid Email or btn_donor_skip_email / "skip"
        donor_consents --> cancelled: Tap btn_consent_cancel or "No"
        donor_consents --> donor_name: Tap btn_consent_agree or "Yes"
        donor_name --> donor_age: cleanSpokenName >= 2 chars
        donor_age --> ineligible_age: Age < 18 or > 65
        donor_age --> donor_gender: Age 18..65
        donor_gender --> donor_weight: btn_gender_male/female/other or text
        donor_weight --> ineligible_weight: Weight < 45 kg (20..250 accepted)
        donor_weight --> donor_blood_group: Weight 45..250 kg
        donor_blood_group --> donor_platelets: btn_donor_bg_* or parsed BG
        donor_platelets --> donor_health: btn_platelets_yes / btn_platelets_no
        donor_health --> donor_city: All Clear OR Issue Flagged (health_clear=false -> paused)
        donor_city --> donor_radius: GPS Pin or Nominatim/Pincode resolved
        donor_radius --> donor_completed: Snap [3,5,10,25,50,100] -> Persist DB + Digital Card
    }

    state "Need Blood Concierge (6 States)" as ReqFlow {
        awaiting_blood_group --> awaiting_location: btn_req_bg_* or BG text
        awaiting_location --> awaiting_choice: GPS Pin or Nominatim/Pincode -> formatLiveBanksReply
        awaiting_choice --> awaiting_blood_group: Tap "Change Blood Group" (btn_change_group)
        awaiting_choice --> awaiting_choice: Type another BG or send new GPS Pin
        awaiting_choice --> awaiting_details: Tap "Alert Donors Now" (btn_find_donors) / "Yes"
        awaiting_details --> search_active: parsePatientDetails -> createBloodRequest (30 km)
        search_active --> search_completed: Tap btn_search_stop_* / "stop searching"
        search_completed --> search_active: Tap btn_search_more_*
    }
```

- **Strict Routing & Anti-Hijack Guards (`ai-responder.js`):**
  1. `STOP` / `ఆపండి` / `रोकें` → immediately resets `slots: {}`, sets `opted_out`.
  2. `btn_search_stop_<id>` (or `stop searching` / `keep stopped` / `found enough`) → calls `stopSearch(reqId)` -> `search_completed`; `btn_search_more_<id>` → calls `resumeSearch(reqId)` -> `search_active`.
  3. Greeting regex `/^(hi|hii+|hello|hey|namaste|నమస్కారం|menu|start|reset)\b/i` or cold message (no session, not location, no buttonId) → returns `ROLE_MENU_PAYLOAD` in `awaiting_role`. *(Note: messages when `state === 'donor_completed'` fall through to `ROLE_MENU_PAYLOAD`.)*
  4. Active `donor_*` states (except `donor_completed`) run BEFORE `need_blood` text parsing so conversational donor answers like *"need to check..."* cannot accidentally restart blood requesting.
  5. **Mid-Flow Shortcuts in Need Blood:**
     - Sending a GPS pin works in `awaiting_role`, `awaiting_blood_group`, `awaiting_location`, and `awaiting_choice` — updating `slots.location` and jumping directly to `awaiting_choice` if `slots.blood_group` is already known!
     - Tapping **`Change Blood Group`** (`btn_change_group`) or typing another blood group inside `awaiting_choice` keeps `slots.location` intact and immediately recalculates `formatLiveBanksReply`.

### 8.3 Complete WhatsApp Button IDs, Titles & Meta Format Limits (`whatsapp-sender.js`)
`buildMetaPayload` automatically enforces Meta Cloud API limits: **max `3` reply buttons** (titles truncated to **`20` chars**, IDs `256` chars), **max `10` list rows** (action button `20` chars, section title `24` chars, row title `24` chars, row description `72` chars):

| Flow / Screen | Interactive Type | Exact Button / Row ID | Exact Title / Label (Pre-Truncation) |
|---|---|---|---|
| Role Menu | Buttons (2) | `btn_role_need_blood`, `btn_role_donor` | `🩸 Need Blood`, `🤝 Become a Donor` |
| Req Blood Group | List (`Choose Blood Group`, sec `Blood Groups`, 8 rows) | `btn_req_bg_<BG>` | `O+`, `O-`, `A+`, `A-`, `B+`, `B-`, `AB+`, `AB-` |
| Bank vs Alert Choice | Buttons (2) | `btn_find_donors`, `btn_change_group` | `🚀 Alert Donors Now`, `Change Blood Group` |
| Search Stop / More | Buttons (1–2) | `btn_search_stop_<reqId>`, `btn_search_more_<reqId>` | `🛑 Stop Searching` / `🛑 Keep Stopped`, `🔍 Search More` |
| Outbound Donor Offer | Buttons (2) | `btn_accept_<reqId>`, `btn_decline_<reqId>` | `✅ Yes, I Can Donate`, `❌ Not Available` |
| Outbound Safety Check | Buttons (2) | `btn_eligible_<reqId>`, `btn_not_eligible_<reqId>` | `✅ Yes, I Am Fit`, `❌ Not Fit Today` |
| Donor Email Skip | Button (1) | `btn_donor_skip_email` | `⏭️ Skip Email` |
| Donor Charter | Buttons (2) | `btn_consent_agree`, `btn_consent_cancel` | `✅ Agree All (6/6)`, `❌ Cancel` |
| Donor Gender | Buttons (3) | `btn_gender_male`, `btn_gender_female`, `btn_gender_other` | `Male`, `Female`, `Other` |
| Donor Blood Group | List (`Select Blood Group`, 8 rows) | `btn_donor_bg_<BG>` | `O+` .. `AB-` |
| Donor Platelets | Buttons (2) | `btn_platelets_yes`, `btn_platelets_no` | `✅ Yes, Willing`, `❌ Whole Blood Only` |
| Donor Health Check | Buttons (2) | `btn_health_clear`, `btn_health_issue` *(plus legacy `btn_health_1/2_*`)* | `✅ All Clear — I'm Fit` *(truncated to 20 chars: `"✅ All Clear — I'm Fi"`)*, `⚠️ Yes, One Applies` |
| Donor Travel Radius | List (`Choose Travel Radius`, 6 rows) | `btn_radius_<km>` | `3 KM`, `5 KM`, `10 KM`, `25 KM`, `50 KM`, `100 KM` |

- **24-Hour Window Template Fallback (`whatsapp-sender.js`):** When sending to `POST https://graph.facebook.com/v19.0/${phoneId}/messages` fails with Meta error code **`131047`** or **`131026`** and `WHATSAPP_ALERT_TEMPLATE_NAME` (or `payload.templateFallback`) is configured, it automatically retries with a `type: 'template'` payload passing `templateParameters` (`[donorName, hospital, bloodGroup]` from `donor-dispatch.js`).
- **Geo/Banks Concierge Proxy (`GET/POST /api/emergency-concierge`):**
  - `?action=geocode&q=...(&lat=&lng=)` → `{ ok, location }`
  - `?action=nearby_banks&lat=...&lng=...(&bg=&limit=10&radius_km=50)` (clamped `limit 1..25`, `radius_km 5..100`) → `{ ok, count, banks }`
  - `formatLiveBanksReply` displays verified partner stock count (`· *X units verified*`) when partner banks exist within range, or *"Discovered via OpenStreetMap — call directly to confirm availability"* with `· Directory listing (call for stock)` and a direct deep-link `https://bloodnorms.vercel.app/#/banks?lat=...&lng=...&place=...&bg=...`.

---

## 9. Low-Latency Multilingual Voice AI Engine (`api/voice-inbound.js` & `api/voice-donor-outbound.js`)

BloodNorms uses **zero DTMF `"Press 1 / Press 2"` IVR menus**. Calls are handled by **Priya** in **English (`en-IN`)**, **Hindi (`hi-IN`)**, or **Telugu (`te-IN`)** with barge-in speech recognition and instant audio caching.

### 9.1 Fast Audio Synthesis, Pre-Warming & TwiML Controls (`api/_lib/twilio.js`)
1. **Primary Natural Human WAV Engine (`GET /api/voice-inbound?tts=1`):**
   - For text `1..450` chars when `GEMINI_API_KEY` is configured and `TWILIO_VOICE_MODE !== 'say'` (and signed URL `< 1900` chars), TwiML embeds `<Play>` pointing to `/api/voice-inbound?tts=1&lang=...&t=...&sig=...` signed with a 16-hex-char HMAC-SHA256 verified via `crypto.timingSafeEqual`.
   - `synthesizeHumanSpeechWav` checks warm container **`TTS_WAV_CACHE`** (**80-entry FIFO map** keyed `${lang}|${cleanText}` → `0 ms` hit), otherwise calls **`gemini-3.8-flash-lite-tts`** (`6500 ms` timeout, fallback **`gemini-2.5-flash-preview-tts`** `6000 ms`) with `voiceName: 'Aoede'`, prepends a 44-byte RIFF/WAVE header (24 kHz mono 16-bit PCM), and returns `audio/wav` with **`Cache-Control: public, max-age=604800, s-maxage=604800`** (7-day Vercel Edge CDN cache).
   - **Ring-Time Pre-Warming (`warmTts`):** `donor-dispatch.js` triggers non-blocking `warmTts(turn0Prompt, 'en')` while firing Twilio `createOutboundCall` (`Timeout: 35s`), pre-caching Turn-0 WAV before the donor picks up.
2. **Automatic `<Say>` Fallback (`voiceForLanguage`):** Used if Gemini key is absent, TTS returns `503`, `TWILIO_VOICE_MODE=say`, or URL exceeds length limits:
   - `en` (`en-IN`) → `TWILIO_VOICE_EN` or `Google.en-IN-Chirp3-HD-Aoede`
   - `hi` (`hi-IN`) → `TWILIO_VOICE_HI` or `Google.hi-IN-Chirp3-HD-Kore`
   - `te` (`te-IN`) → `TWILIO_VOICE_TE` or `Google.te-IN-Chirp3-HD-Aoede`
3. **Adaptive Speech `<Gather>` (`gatherTwiml`):**
   - Attributes: `input="speech"`, `speechModel="default"`, `timeout="7"`, `method="POST"`, dynamic domain **`hints`** (`voiceHintsForRequestState`, `voiceHintsForDonorState`, language & yes/no/health hints), and adaptive **`speechTimeout`**:
     - **`speechTimeout="1"`** (snappy 1s end-of-speech trigger) on short-slot turns: inbound `awaiting_language`, `req_blood_group`, `req_units`, `donor_consents`, `donor_age`, `donor_gender`, `donor_weight`, `donor_blood_group`, `donor_platelets`, `donor_health`, `donor_radius`, and all outbound donor turns (`step=lang`, `step=offer`, `step=eligibility`).
     - **`speechTimeout="auto"`** on open dictation turns: `awaiting_role`, `req_location`, `req_patient_name`, `donor_name`, `donor_city`.

### 9.2 Fast NLU, Active Listening & Mid-Call Corrections (`ai-parser.js` & `ai-voice-brain.js`)
- **Sub-Second JSON Engine (`extractJsonWithAI`):**
  1. **`gemini-3.5-flash-lite`** (`3800 ms`, `temperature: 0.2`, `maxOutputTokens: 280`, `responseMimeType: 'application/json'`, **no `thinkingConfig`**) — observed live latency `~711 ms` standalone, `1.1–1.9s` full multi-turn JSON.
  2. **`gemini-flash-lite-latest`** (`4200 ms` fallback).
  3. **`OPENROUTER_API_KEY`** (`OPENROUTER_MODEL || 'openai/gpt-4o-mini'`, `reasoning: { enabled: false }`, `4500 ms` fallback).
- **Deterministic Fast-Path (`hasQuickAnswer` / `hasQuickSlot`):** Clean `1–3` word replies without question words (e.g., `"O positive"`, `"yes"`, `"male"`, `"2 units"`) bypass LLM round-trips and resolve in `< 1 ms`.
- **Active Question & Uncertainty Handling (`isQuestionOrConditional` + `direct_answer` + `mergeAnswerAndNextPrompt`):**
  - `parseYesNo` returns `null` (not false `false`) for ambiguous phrases like `"not sure"`, `"maybe"`, `"wait"`, `"no idea"`, `"let me think"`.
  - `isQuestionOrConditional` catches `'?'`, English/Romanized Telugu-Hindi words (`how`, `where`, `free`, `already`, `wait`, `change`, `sorry`, `ekkada`, `entha`, `eppudu`, `cheppandi`, `dabbula`, `kahan`, `kitna`, `batao`, `paise`, `aagandi`, `ruko`, `badlo`), and Unicode Telugu/Hindi question scripts.
  - `converseVoiceTurn` passes up to `6` turns (`slots.history`), instructs Priya to answer any question warmly in `direct_answer` (`<= 18` words) within a `<= 22`-word limit, enforces zero 3-month ban rules and no male pregnancy questions, and sets `correction: true` when the caller amends a field.
  - After extracting spoken slots and advancing `state`, `mergeAnswerAndNextPrompt(directAnswer, nextPrompt)` combines Priya's answer with the **true next missing step** and deduplicates normalized substring overlap so Priya never repeats already-answered questions or echoes the same prompt twice.

### 9.3 Inbound Call (`POST /api/voice-inbound`) & Outbound Call (`POST /api/voice-donor-outbound`) Flows
- **Inbound Call (`sessionKey: "call:" + callSid`, up to `2` silence retries):**
  1. **Turn 0:** Plays `LANGUAGE_GREETING` (`en`, `speechTimeout="1"`).
  2. **`awaiting_language` → `awaiting_role` (or Direct Jump):** Extracts language + any early role/blood group/units/hospital/patient name. Saves session and `voice_calls` row in parallel (`Promise.all`).
  3. **Branch A (`need_blood`):** Collects missing fields across `req_blood_group` → `req_units` → `req_location` → `req_patient_name` (supporting `ai.correction === true` overrides). On completion, runs `createBloodRequest({ origin: 'voice' })` + `formatLiveBanksReply({ isVoice: true })` in parallel, sends caller a WhatsApp Live Tracking link with `[🛑 Stop Searching]`, reads `localizeVoiceAnnouncement` finale, and hangs up.
  4. **Branch B (`become_donor` via `donor-registration.js`):** Runs `donor_consents` → `donor_name` → `donor_age` → `donor_gender` → `donor_weight` → `donor_blood_group` → `donor_platelets` → `donor_health` → `donor_city` → `donor_radius`, dynamically skipping any slot already spoken (`resolveNextVoiceDonorState`), calling `finishVoiceDonorRegistration` once all fields complete (persists donor, texts Digital Donor Card + `/#/donor?donorId=...` to WhatsApp, hangs up warmly).
- **Outbound Donor Call (`sessionKey: "out:" + contact.id`, up to `1` silence retry):**
  1. **Concurrency Guards:** If `contact.status` is already decided via WhatsApp/App OR parent request is in `['enough_donors', 'fulfilled', 'cancelled', 'expired']`, thanks donor in their language and hangs up immediately.
  2. **Steps `lang` → `offer` → `eligibility`:** If donor immediately says *"Yes I can donate"* on `step=lang`, skips `offer` straight to `eligibility`. Answers hospital/distance/free/cooldown questions live on `offer`. Upon fit confirmation on `eligibility`, runs `confirmContactByChannel(..., 'accepted', 'voice')`, speaks spaced 6-digit OTP code, sends hospital + requester phone to donor's WhatsApp, alerts requester, and hangs up.
- **Call Status Callback (`event=status`):** Records duration, outcome, and estimated cost **`Math.ceil(dur / 60) * 1.8`** INR (when `dur > 0`) into `voice_calls` (`maskPhone`), and logs `busy`/`no-answer`/`failed`/`canceled` onto `request_contacts.channel_status_call`.

---

## 10. Dual-Channel Dispatch, Cross-Channel Sync & 4-Layer Self-Request Guard (`api/donor-dispatch.js`)

- **`POST /api/donor-dispatch` Actions:** `dispatch` (`dispatchEmergency`), `widen` (`expandSearchRadius`), `stop` (`stopSearch`), and `sync_accept` (`confirmContactByChannel` from Flutter app).
- **Parallel Fanout (`dispatchEmergency`):**
  1. Validates active request (`!['cancelled', 'fulfilled', 'expired']`), calls `find_nearby_eligible_donors` at `current_ring_km` (default `30.0 km`), takes up to `WAVE_FANOUT_LIMIT = 5` non-self, uncontacted donors, and inserts `request_contacts` rows with random 6-digit `donation_code`.
  2. Runs `notifySingleDonor` in parallel: `waPromise` (Meta interactive alert with `templateFallback: 'donor_emergency_alert'`) + `voicePromise` (`warmTts` Turn-0 WAV + `createOutboundCall` 35s timeout) via `Promise.allSettled`.
- **Cross-Channel Sync (`confirmContactByChannel`):**
  - **Idempotent:** Late double-taps on an already decided contact return `{ ok: true, alreadyDecided: true, priorChannel }` and re-send existing OTP if accepted.
  - **WhatsApp / App First:** Tapping Accept immediately calls `cancelOrEndCall(contact.call_sid)` (`Status=canceled` → fallback `Status=completed`) and patches `channel_status_call`.
  - **Voice First:** Updates `confirmed_channel = 'voice'` and sends a matching WhatsApp OTP pass / decline acknowledgement so the donor never re-responds to the stale alert.
  - **Target Cap Reached (`acceptedCount >= 3`):** Sets request status `'enough_donors'`, runs `cancelRingingCallsForRequest` on all remaining `calling`/`contacting`/`queued` contacts, and messages the requester with `[🛑 Keep Stopped]` (`btn_search_stop_<id>`) & `[🔍 Search More]` (`btn_search_more_<id>`).
- **4-Layer Self-Request Guard:** Prevents a requester from ever receiving, accepting, or seeing themselves as a donor when `requester_phone` (normalized trailing 10 digits `last10`) matches `donors.phone` or `donors.whatsapp_number` (or `requester_id === donor.user_id`):
  1. **SQL RPC (`0024_self_request_guard.sql`):** `dispatch_request_to_donors` filters matching donors before inserting.
  2. **Serverless Dispatch (`api/donor-dispatch.js`):** Filters RPC results via `isSelfDonorForRequest`, deletes stray self rows, skips inside `notifySingleDonor`, and blocks inside `confirmContactByChannel` & `handleDonorResponse`.
  3. **Flutter Donor Alerts (`DonorAlertService`):** Excludes self-matching requests from `/donor/alerts` and re-blocks inside `acceptDonorAlert`.
  4. **Flutter Live Tracking (`RequestSearchService`):** Excludes self-matching donors from `getRequestContacts` and `findNearbyDonors`.

---

## 11. Pan-India Geolocation & OpenStreetMap Overpass Discovery (`api/_lib/geo.js`)

- **`resolveLocation(locationObj, fallbackText)`:**
  1. **Raw GPS Coordinates:** Uses valid `(lat, lng)` + `Nominatim /reverse` (`4500 ms` timeout).
  2. **6-Digit Indian Pincode (`\b([1-9][0-9]{5})\b`):** Queries Supabase RPC `pincode_lookup` first, falling back to `Nominatim` `postalcode=...&country=India` (`5000 ms` timeout).
  3. **Free-Text Hospital / Area / City (`>= 2` chars):** Queries `Nominatim` `countrycodes=in` (`5000 ms` timeout). Returns `{ resolved: false }` on failure — never fakes a location.
- **`fetchNearestBanks(lat, lng, bloodGroup, limit, radiusKm)`:**
  1. Queries Supabase `nearest_banks` RPC (`p_max_km`, verified Haversine distance, sets `isPartnerVerified: true`).
  2. When partner banks are empty (or on client when none exist within `25 km` in `BloodBankService`), runs `queryExternalBloodBanks` (`radiusMeters` capped at `60,000 m`):
     - **Overpass QL (`5500 ms` timeout):** Queries `nwr["amenity"="blood_bank"]`, `nwr["healthcare"="blood_bank"]`, and `nwr["healthcare:speciality"~"blood",i]` against `https://overpass-api.de/api/interpreter` first, falling back to `https://overpass.kumi.systems/api/interpreter`, deduplicating by name and sorting nearest-first.
     - **Nominatim Viewbox Fallback (`5000 ms` timeout):** If both Overpass servers return empty/error, searches `q=blood+bank&countrycodes=in&bounded=1` in bounding delta `max(0.25, radiusMeters / 111000)`.

---

## 12. Complete Supabase Schema, All 24 Migrations (`0001`–`0024`) & RPC Catalog

### 12.1 Runtime Schema & All 24 Migrations (`supabase/00_master_schema.sql` + `0001`..`0024`)
`00_master_schema.sql` establishes the standalone runtime schema (`profiles`, `blood_banks`, `bank_stock`, `donors`, `donor_location`, `requests`, `request_contacts`, `donations`, `supabase_realtime` publication, and initial 5 banks/donors), layered with 24 sequential migrations:

| Migration | Primary Tables / Extensions / Triggers / RPCs Added |
|---|---|
| `0001_init.sql` | Extensions `uuid-ossp`, `postgis`; 7 enums (`blood_group`, `blood_component`, `request_urgency`, `request_status`, `contact_status`, `donor_state`, `trust_level`); 19 core tables + 16 RLS policies; `is_admin()`, `rl_hit()`, `is_compatible()` |
| `0002_cron.sql` | `claim_requests_for_tick` (`FOR UPDATE SKIP LOCKED` lease locking), `expire_old_requests` |
| `0003_storage.sql` | Private `slips` & `donor-docs` buckets (`5 MB` limit, JPEG/PNG/WEBP/PDF) + user-folder RLS |
| `0004_inbound.sql` | `requests.origin`, `inbound_sessions`, `request_access_keys`, `pincodes`, `voice_calls`; `nearest_banks`, `pincode_lookup`, `mint_request_access_key`, `resolve_request_access_key`, `ai_voice_seconds_today`, `create_request_for_user`, `reveal_donor_phone_for_user` |
| `0005_bank_console.sql` | `bank_staff`, `bank_staff_invites`, `bank_stock_history`, `bank_camps`, `camp_signups`; trigger `bank_stock_log`; 12 bank/camp RPCs (`bank_set_stock`, `bank_confirm_donation`, `bank_reject_donation`, `bank_expected_donors`, `bank_create_camp`, `join_camp`, etc.) |
| `0006_roles.sql` | `has_admin_role(p_required_role)` hierarchy + seed banks (`Rotary Central`, `GGH`, `Indian Red Cross`) & `pincodes` |
| `0007_milestones_and_notifications.sql` | `donor_badges`, `notifications`, `donors.badge_level`, `bank_check_in_camp_attendee` milestone awarder (`bronze_hero`..`centurion`) |
| `0008_admin_expansion_am0.sql` | `admin_roles` (10 seeded roles), `admin_permissions` (22 codes), `admin_role_permissions`, `admin_user_roles`, `admin_break_glass_grants` (2h TTL), `feature_flags` (7 flags), `has_permission()`, immutable `trg_audit_logs_immutable` (`42501`) |
| `0009_admin_am1_approvals.sql` | `admin_sessions`, `approval_requests` (`four_eyes_check` `checker_id <> maker_id`, 24h TTL), `admin_step_up_tokens` (5m TOTP), `submit_approval_request`, `decide_approval_request`, `verify_step_up_code`, `revoke_admin_session` |
| `0010_admin_am2_maintenance.sql` | `maintenance_windows` (7 scopes `web/donor/bank/public/whatsapp/phone/api`), `check_maintenance_status`, `set_maintenance_mode`, `extend_maintenance_window` |
| `0011_admin_am3_exports.sql` | `data_exports` (`tier_1_aggregate`, `tier_2_masked`, `tier_3_identifiers`, 15m TTL, SHA-256 + watermark), `export_templates`, `scheduled_exports`, `rpt_emergency_requests_summary`, `create_data_export` |
| `0012_admin_am4_ledgers_and_costs.sql` | `cost_rate_cards` (`whatsapp_utility` ₹0.35, `whatsapp_marketing` ₹0.85, `twilio_voice_min` ₹1.80, `gemini_live_min` ₹2.40, `sms_failover` ₹0.28), `cost_events`, `record_cost_event`, `get_daily_spend_summary` |
| `0013_admin_am5_operations_desks.sql` | `requester_profiles`, `prescription_reviews` (7-day auto delete), `needs_human_cases`, `on_call_shifts` |
| `0014_admin_am6_am7_am8_expansion.sql` | `hospitals`, `ai_prompt_versions`, `ai_eval_runs` |
| `0015_admin_am9_am10_am11.sql` | `safety_incidents` (`P1_critical`..`P4_minor`), `dpdp_requests` (`erasure`/`export`/`rectification`), `partners` |
| `0016_geo_targeted_broadcasts.sql` | `regional_broadcasts`, initial `preview_broadcast_audience`, `dispatch_geo_broadcast` |
| `0017_location_aware_camps_and_preferences.sql` | Donor & camp location columns (`city`, `area`, `pincode`, `travel_radius_km`, `lat`, `lng`, `is_away`, `away_reason`, `away_until`) + updated `preview_broadcast_audience` / `dispatch_geo_broadcast` targeting `bank_camps` |
| `0018_performance_indexes.sql` | 10 performance indexes across `audit_logs`, `requests`, `voice_calls`, `donors` |
| `0019_usage_events_and_cost_guardrails.sql` | `usage_events` table + immutable `trg_usage_events_immutable` + `app_settings.cost_guardrails` (`50000.0` daily spend cap, `600s` max call) |
| `0020_retention_and_suppression.sql` | `suppression_list` (unique `phone_hash`), `check_phone_suppressed`, `purge_expired_ephemeral_data` (>90d closed requests, >60d notifications) |
| `0021_harden_performance_and_security.sql` | 12 covering FK indexes, PostGIS `spatial_ref_sys` RLS, `SET search_path = 'public'`, tightened staff/admin RLS, least-privilege RPC `REVOKE/GRANT`, `storage_public_insert_scoped` |
| `0022_voice_and_omnichannel_sync.sql` | Adds `platelets_ok`, `health_clear`, `health_answers`, `consents_*`, `registered_via` on `donors`; `call_sid`, `wa_message_id`, `channel_used`, `confirmed_channel` on `request_contacts`; `uq_inbound_sessions_session_key`; enables WhatsApp & Voice inbound in `app_settings`; updates `find_nearby_eligible_donors` (enforcing `is_away = false`, `health_clear = true`, donor travel cap) & `dispatch_request_to_donors` |
| `0023_pan_india_helpline_settings.sql` | Sets `coverage_region = "Pan-India"`, `helpline_phone = "+919849497911"`, `telephony_settings` (`+15703881774`), `ai_voice_system_prompt` |
| `0024_self_request_guard.sql` | Replaces `dispatch_request_to_donors` to exclude any donor matching `requester_id` or trailing 10 digits of `requester_phone` across `donors.phone` & `donors.whatsapp_number` |

### 12.2 Core Tables, Enums & Immutability Rules
- **PostgreSQL Enums (`0001`):** `blood_group` (`A+..O-`), `blood_component` (`whole_blood`, `red_cells`, `platelets`, `plasma`), `request_urgency` (`now`, `within_6h`, `within_24h`, `planned`), `request_status` (`searching`, `waiting_requester`, `enough_donors`, `exhausted`, `fulfilled`, `cancelled`, `expired`), `contact_status` (`queued`, `contacting`, `accepted`, `standby`, `declined`, `no_answer`, `ineligible`, `on_the_way`, `arrived`, `donated`, `cancelled`), `donor_state` (`draft`, `pending`, `active`, `paused`, `suspended`, `deleted`), `trust_level` (`unverified`, `phone_verified`, `fully_verified`, `proven`).
- **Key Tables:**
  - `requests` + `request_contacts` + `request_donor_cards` + `donations` *(Realtime enabled; `request_contacts` stores `donation_code`, `confirmed_channel`, `channel_status_call`, `channel_status_whatsapp`, `call_sid`, `wa_message_id`)*
  - `donors` + `donor_location` + `donor_badges` + `consents` *(Donor availability `state`, `is_away`, `health_clear`, `health_answers`, `platelets_ok`, `travel_radius_km`, `registered_via`)*
  - `blood_banks` + `bank_stock` + `bank_stock_history` + `bank_camps` + `camp_signups` *(Verified inventory, camp capacity & check-in tracking)*
  - `inbound_sessions` (`session_key` unique, `wa:` / `call:` / `out:`, 45–60 min TTL) & `voice_calls` *(Call duration, masked phone, INR cost, outcome only — **zero audio or transcripts stored**)*
  - `approval_requests` (`four_eyes_check`: `checker_id IS NULL OR checker_id <> maker_id`), `data_exports` (`BN-EXP-...` watermark, 15m expiry), `suppression_list` (`phone_hash`), `audit_logs` & `usage_events` (**DB triggers block `UPDATE` and `DELETE` with SQLSTATE `42501`**).

### 12.3 Key Security-Definer & Query RPCs
- **Geospatial Donor Dispatch:**
  - `find_nearby_eligible_donors(p_hospital_lat, p_hospital_lng, p_blood_group, p_allow_compatible, p_radius_km)` → matches `state = 'active'`, `is_away = false`, `health_clear = true`, exact-group priority then Haversine `<= least(p_radius_km, donor travel cap)` (`authenticated, service_role`).
  - `dispatch_request_to_donors(...)` (`0024_self_request_guard.sql`) → excludes `requester_id` and trailing 10 digits of `requester_phone` (`donors.phone` & `donors.whatsapp_number`), queues up to 5 `request_contacts` rows with 6-digit `donation_code`.
- **Blood Banks & Pincodes:**
  - `find_nearby_banks_with_stock(...)` & `nearest_banks(...)` (`public, anon, authenticated`) → returns banks with stock units & Trust Score ordered by Haversine distance.
  - `pincode_lookup(p_code)` → resolves 6-digit Indian PIN code to office/district/state/coordinates.
- **Blood Bank Operations:** `bank_set_stock(p_rows jsonb)`, `bank_confirm_donation(p_code, p_donor_last4)`, `bank_reject_donation(p_code, p_reason)`, `bank_expected_donors()`, `bank_create_camp(...)`, `bank_check_in_camp_attendee(...)` (increments donation counters & awards `donor_badges`).
- **Admin Governance & Maintenance:** `preview_broadcast_audience(...)`, `dispatch_geo_broadcast(...)`, `submit_approval_request(...)`, `decide_approval_request(...)`, `create_data_export(...)`, `check_phone_suppressed(...)`, `purge_expired_ephemeral_data()`, `claim_requests_for_tick(...)`, `expire_old_requests()`, `ai_voice_seconds_today()`.

---

## 13. Environment Variables, Twilio & Meta Dashboard Webhooks & CI/Deploy

### 13.1 Environment Variables (`.env` & Vercel Server Settings)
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
# Optional: TWILIO_VOICE_MODE=say  |  TWILIO_VOICE_EN / TWILIO_VOICE_HI / TWILIO_VOICE_TE

# ── Meta WhatsApp Cloud API ──────────────────────────────────────────────────
WHATSAPP_PHONE_NUMBER_ID=1427256480473692
WHATSAPP_BUSINESS_ACCOUNT_ID=1377691520897369
WHATSAPP_ACCESS_TOKEN=<meta-access-token>
WHATSAPP_WEBHOOK_VERIFY_TOKEN=bloodnorms_wa_verify
WHATSAPP_DISPLAY_PHONE=+919052493747
# Optional cold-outreach Utility template when 24h session window closed:
# WHATSAPP_ALERT_TEMPLATE_NAME=blood_emergency_alert
# WHATSAPP_ALERT_TEMPLATE_LANG=en_US

# ── Conversational AI & Helpline ─────────────────────────────────────────────
GEMINI_API_KEY=<gemini-key>
OPENROUTER_API_KEY=<openrouter-key>
OPENROUTER_MODEL=nvidia/nemotron-3.5-lightning:free
EMERGENCY_HELPLINE_PHONE=+919849497911
APP_ENVIRONMENT=production
DEBUG_MODE=false
```

### 13.2 Twilio Console Dashboard Setup (`+1 570 388 1774`)
Under **Twilio Console → Phone Numbers → Manage → Active numbers → `+15703881774`**:
1. **Configure with:** `Webhook, TwiML Bin, Function, Studio Flow, Proxy Service`
2. **A call comes in:** **Webhook** → `https://bloodnorms.vercel.app/api/voice-inbound` (**HTTP `POST`**)
3. **Call status changes:** `https://bloodnorms.vercel.app/api/voice-inbound?event=status` (**HTTP `POST`**)
   > Outbound donor alert calls set their `Url` (`/api/voice-donor-outbound?...`) and `StatusCallback` dynamically per-call via Twilio REST API, so only the inbound webhook is needed in the Console.
4. **Voice Geo-Permissions:** Enable **India (`+91`)** under **Voice → Settings → Geo Permissions**.
5. **Trial Account Testing:** While on Twilio Trial, add test recipient numbers under **Phone Numbers → Manage → Verified Caller IDs** (or upgrade out of Trial to call any Indian mobile number freely).

### 13.3 Meta WhatsApp Dashboard Setup (`+91 90524 93747`)
In **Meta App Dashboard → WhatsApp → Configuration → Webhook**:
- **Callback URL:** `https://bloodnorms.vercel.app/api/webhook`
- **Verify Token:** `bloodnorms_wa_verify` (must match `WHATSAPP_WEBHOOK_VERIFY_TOKEN`)
- **Subscribed Fields:** `messages`

### 13.4 GitHub Actions CI & User Deployment Steps
- **CI Gates (`.github/workflows/ci.yml` on `main`):**
  1. `flutter-quality-gate`: Flutter `3.44.1` `stable` → `flutter pub get` + `flutter analyze --no-fatal-infos`.
  2. `serverless-api-gate`: Node.js `22` → `node -c` across every `api/**/*.js` file.
  3. `database-lint`: Confirms SQL migration count `>= 23` under `supabase/migrations/`.
- **User-Run Supabase Migration & Vercel Production Deploy:**
  1. Execute [`supabase/migrations/0024_self_request_guard.sql`](supabase/migrations/0024_self_request_guard.sql) in the **Supabase SQL Editor**.
  2. Build & deploy when ready:
     ```powershell
     cd c:\BloodNorms
     flutter pub get
     flutter analyze --no-fatal-infos --no-fatal-warnings
     flutter build web -o public
     $env:NODE_OPTIONS="--dns-result-order=ipv4first"
     vercel --prod --yes
     ```

---

## 14. Repository Structure & Local Verification Commands

```text
BloodNorms/
├── api/                         # Vercel Serverless Endpoints (Node.js)
│   ├── webhook.js               # Meta WhatsApp webhook (status logging + 2-stage router)
│   ├── ai-responder.js          # Unified WhatsApp role menu & intake state machine
│   ├── voice-inbound.js         # Inbound EN/HI/TE AI call handler + /?tts=1 WAV server
│   ├── voice-donor-outbound.js  # Outbound donor alert AI call handler (lang -> offer -> safety)
│   ├── donor-dispatch.js        # Dual fanout, warmTts, cross-sync & 4-layer self-request guard
│   ├── emergency-concierge.js   # Request creator, Pan-India bank formatter & OSM HTTP proxy
│   ├── whatsapp-sender.js       # Meta v19.0 sender, button/list truncation & template fallback
│   └── _lib/                    # ai-voice-brain.js, ai-parser.js, donor-registration.js,
│                                # geo.js, phone.js, supabase.js, twilio.js
├── assets/branding/EMGNCY.png   # Main EMGNCY app logo bundled strictly for in-app UI & launch icons
├── lib/                         # Flutter Application (Requester, Donor, Bank, Admin, Shared)
├── web/                         # Web entry, favicon.png, icons/, manifest.json & #emgncy-launch-splash
├── android/ & ios/              # Native Android/iOS launcher icons & launch splash resources
├── public/                      # Prebuilt Flutter Web SPA served by Vercel
├── supabase/
│   ├── 00_master_schema.sql     # Standalone runtime schema + initial seeds
│   └── migrations/              # 24 sequential SQL migrations (0001..0024)
├── vercel.json                  # Non-/api/ SPA rewrite to /index.html
├── .vercelignore                # Keeps build/docs/source out of Vercel upload bundle
├── .env.example                 # Sanitized 24-key environment template (copy to .env)
├── LICENSE                      # MIT License
├── LICENSING.md                 # Multi-layer SPDX licensing architecture (MIT OR Apache-2.0 / CC-BY-4.0 / ODbL)
├── NOTICE                       # Legal attribution, trademark reservation & clinical coordination disclaimer
├── DCO.md                       # Developer Certificate of Origin v1.1 (commit sign-off requirements)
├── TRADEMARKS.md                # Brand, emergency helpline & fork-naming policy
├── THIRD_PARTY_LICENSES.md      # Complete package/database/OSM attribution ledger
├── CONTRIBUTING.md              # Contributor workflow, architecture invariants & PR guide
├── CODE_OF_CONDUCT.md           # Contributor Covenant v2.1 + humanitarian/DPDP rules
├── AGENTS.md                    # AI coding agent safety boundaries & verification commands
├── SECURITY.md                  # Vulnerability reporting & DPDP Act 2023 security architecture
├── GOVERNANCE.md                # Open-source roles, RFCs & non-commercial charter
├── SUPPORT.md                   # Community help vs real medical emergency channels
└── .github/
    ├── CODEOWNERS               # Maintainer review ownership across subsystems
    ├── PULL_REQUEST_TEMPLATE.md # Pre-merge invariant & verification checklist
    ├── ISSUE_TEMPLATE/          # Bug, Feature Proposal & L10n/Clinical forms + config
    └── workflows/ci.yml         # Flutter lint + Node syntax + SQL migration count CI
```

```powershell
# Flutter static analysis
flutter analyze --no-fatal-infos --no-fatal-warnings

# Node.js syntax check across all serverless endpoints & helpers
Get-ChildItem -Path api -Recurse -Filter *.js | ForEach-Object { node -c $_.FullName }
```

---

## 15. Open-Source Governance & Community Collaboration (`GOVERNANCE.md` & `SUPPORT.md`)

BloodNorms is maintained as an open, non-commercial humanitarian infrastructure project governed collaboratively via [`GOVERNANCE.md`](GOVERNANCE.md) and [`SUPPORT.md`](SUPPORT.md):

- **Project Charter & Stewardship (`GOVERNANCE.md`):**
  - Enforces a **100% free & non-commercial core** — upstream releases never charge families, sell donor leads, or prioritize paid blood brokerage.
  - Defines three community roles (**Contributors**, **Domain Reviewers**, and **Maintainers** `@bloodnorms/maintainers`) mapped cleanly via [`.github/CODEOWNERS`](.github/CODEOWNERS).
  - Requires public architectural/RFC issues before altering database enums/migrations, cooldown/safety policies, or Voice/WhatsApp routing states.
- **Support & Issue Workflows (`SUPPORT.md` & `.github/ISSUE_TEMPLATE/`):**
  - Clear separation between **real medical emergencies** (`108`, Desk `+91 98494 97911`, WhatsApp `+91 90524 93747`) and **developer/self-hosting issues** on GitHub.
  - Structured GitHub issue forms automatically collect reproducible subsystem context without leaking PII:
    - [🐛 Bug Report](.github/ISSUE_TEMPLATE/bug_report.yml)
    - [✨ Feature or Architecture Proposal](.github/ISSUE_TEMPLATE/feature_request.yml)
    - [🌐 Language Localization or Clinical Improvement](.github/ISSUE_TEMPLATE/localization_or_clinical.yml)
    - [🔒 Security Advisory Link](.github/ISSUE_TEMPLATE/config.yml)

---

## 16. Contributor Guide & Local Open-Source Setup (`CONTRIBUTING.md`)

All contribution rules, branch conventions, subsystem standards, and pre-PR gates live in [`CONTRIBUTING.md`](CONTRIBUTING.md):

1. **Sanitized Bootstrap Template (`.env.example`):**
   - Contributors start by copying [`.env.example`](.env.example) → `.env` (verified gitignored by [`.gitignore`](.gitignore)) and inserting their own development Supabase, Twilio, Meta Cloud API, and Gemini sandbox tokens.
2. **Pull Request & CI Collaboration ([`.github/PULL_REQUEST_TEMPLATE.md`](.github/PULL_REQUEST_TEMPLATE.md)):**
   - Every PR targeting `main` validates **3 mandatory GitHub Actions CI gates** ([`.github/workflows/ci.yml`](.github/workflows/ci.yml)):
     1. `flutter-quality-gate`: `flutter pub get` + `flutter analyze --no-fatal-infos`
     2. `serverless-api-gate`: `node -c` across every `api/**/*.js` file on Node `22`
     3. `database-lint`: verifies all `24+` sequential SQL migrations in `supabase/migrations/`
3. **Invariant Guardrails Required in Every PR:**
   - **4-Layer Self-Request Guard** (`0024_self_request_guard.sql`, `donor-dispatch.js`, `DonorAlertService`, `RequestSearchService`)
   - **Zero 3-Month Post-Acceptance Cooldown** (`maleCoolingMonths = 0`, `femaleCoolingMonths = 0`)
   - **Gender-Filtered Health Quick-Check** (`femaleOnly: true` hidden for `male` & `other` donors)
   - **Pan-India Overpass + Nominatim Honesty** (centroid `20.5937, 78.9629` rejected; unmatched searches return `{ resolved: false }`)
   - **Meta Interactive Caps** (`<= 3` reply buttons at `<= 20` chars; `<= 10` list rows)
   - **Additive-Only SQL Migrations** (`0025+`, `SET search_path = 'public'`, explicit `REVOKE`/`GRANT`)

---

## 17. AI Coding Agents & Multi-Agent Rules (`AGENTS.md`)

BloodNorms provides a root [`AGENTS.md`](AGENTS.md) charter tailored for human-supervised AI coding agents and automated review workflows:

- **Subsystem Ownership Boundaries:** Explicit architecture map across Flutter (`lib/`), Vercel Node.js serverless endpoints (`api/`), and PostgreSQL/PostGIS migrations (`supabase/`).
- **Mandatory Safety Guardrails for Agents:**
  - Never expose `.env`, `.vercel/`, or add `.env` into `pubspec.yaml` `assets:`.
  - Never pass `thinkingConfig` to `gemini-3.5-flash-lite` or `gemini-flash-lite-latest` (`400 INVALID_ARGUMENT`).
  - Never disable `isQuestionOrConditional`, `direct_answer`, `mergeAnswerAndNextPrompt`, `correction` slot overrides, `TTS_WAV_CACHE`, or `<Say>` Google Chirp3-HD fallback.
  - Never weaken `trg_audit_logs_immutable`, `trg_usage_events_immutable`, `four_eyes_check`, or `sanitizeCsvCell`.
  - Never run autonomous production deploys (`vercel --prod`) or irreversible DB drops without explicit human authorization.
- **Verification Discipline:** Agents must execute `flutter analyze --no-fatal-infos --no-fatal-warnings` and `node -c` across `api/**/*.js` after edits and report exact exit status cleanly.

---

## 18. Code of Conduct & Security Disclosure (`CODE_OF_CONDUCT.md` & `SECURITY.md`)

- **Community & Humanitarian Conduct ([`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md)):**
  - Adopts **Contributor Covenant v2.1** extended for clinical blood emergency integrity: zero harassment, respectful multilingual collaboration, strict confidentiality (never test against unconsented mobile numbers or leak patient details), and enforced maintenance escalation via `ops@bloodnorms.org`.
- **Vulnerability Disclosure & DPDP Compliance ([`SECURITY.md`](SECURITY.md)):**
  - Private vulnerability reporting via **GitHub Security Advisories** on `bloodnorms/BloodNorms` or `ops@bloodnorms.org` (never public issues).
  - Documents zero-secret client bundling, RLS + `0021` RPC revocations, timing-safe HMAC-SHA256 signing on `/api/voice-inbound?tts=1`, zero audio/transcript persistence in `voice_calls`, SHA-256 `suppression_list`, Four-Eyes approvals, and CSV formula sanitization.

---

## 19. MIT License & Open-Data Attribution (`LICENSE`)

- **Software License:** Released under the permissive [**MIT License**](LICENSE) (`Copyright (c) 2026 BloodNorms Contributors`) — free to inspect, fork, self-host across states/hospitals, improve, and redistribute with copyright attribution.
- **Open-Data & Ecosystem Acknowledgments:**
  - Map data & Pan-India blood bank discovery powered by [**OpenStreetMap**](https://www.openstreetmap.org/copyright) (ODbL), **Overpass API**, and **Nominatim**.
  - Cross-platform client powered by **Flutter**, **GoRouter**, **Riverpod**, **flutter_map**, and **Supabase**.

### Multi-Layer Legal & Licensing Architecture ([`LICENSING.md`](LICENSING.md))
To give hospitals, civic organizations, government blood centers, and downstream developers full legal protection across **code, AI prompts, docs, map data, brand marks, and contributor provenance**, BloodNorms pairs [`LICENSE`](LICENSE) with a multi-layer legal stack:

| Scope / Artifact Layer | SPDX / Framework | Governance File | Why It Matters |
|---|---|---|---|
| **Source Code & SQL DDL** (`lib/`, `api/`, `supabase/`) | **`MIT OR Apache-2.0`** | [`LICENSE`](LICENSE) & [`LICENSING.md`](LICENSING.md) | Combines maximum downstream **MIT** compatibility with **Apache-2.0** express **patent grant**, patent retaliation termination, contribution licensing, and liability protection. |
| **Documentation & Multilingual AI Copy** (`README.md`, `*.md`, EN/HI/TE scripts) | **`CC-BY-4.0`** | [`LICENSING.md`](LICENSING.md) | Ensures training docs, clinical checklists, and voice/WhatsApp prompts stay open and reusable with proper attribution. |
| **Geospatial Map & Directory Data** (OSM Overpass & Nominatim) | **`ODbL-1.0`** | [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md) | Honors OpenStreetMap share-alike & attribution terms for Pan-India blood bank discovery. |
| **Contributor Provenance** (Every PR & Commit) | **`DCO-1.1`** | [`DCO.md`](DCO.md) | Requires `Signed-off-by:` provenance certifying clean IP ownership and zero confidential or patient data leaks. |
| **Brand Marks, `EMGNCY` Logo & Helplines** (`BloodNorms`, `EMGNCY.png`, `+91 98494 97911`, `+91 90524 93747`) | **Reserved Trademarks & Clinical Notice** | [`TRADEMARKS.md`](TRADEMARKS.md) & [`NOTICE`](NOTICE) | Reserves both **`BloodNorms`** and the **`EMGNCY`** in-app/launcher mark (`assets/branding/EMGNCY.png`, favicons, PWA/native launchers; **in-app & launcher use only**), blocking impersonation or paid blood-brokerage forks while clarifying software coordination vs medical decision-making (`NBTC` / `DPDP Act 2023`). |
| **Upstream Dependency Inventory** (`pubspec.yaml` & Backend Stack) | `MIT`, `BSD-3-Clause`, `Apache-2.0`, `PostgreSQL`, `GPL-2.0+` (DB PostGIS) | [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md) | Audits every Flutter/Dart package (`cupertino_icons`, `supabase_flutter`, `go_router`, `flutter_riverpod`, `flutter_map`, `latlong2`, `geolocator`, etc.) cleanly. |

---

> *BloodNorms Emergency Blood Network · Open-Source (MIT) · Production Helpline: **+91 98494 97911** · WhatsApp Bot: **+91 90524 93747** · Voice AI: **+1 570 388 1774***
