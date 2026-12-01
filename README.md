# 🩸 BloodNorms — Pan-India Omnichannel Emergency Blood & Donor Coordination Platform

[![Flutter Web & Mobile](https://img.shields.io/badge/Frontend-Flutter%20%2B%20GoRouter%20%2B%20Riverpod-02569B?logo=flutter)](https://flutter.dev)
[![Backend](https://img.shields.io/badge/Backend-Supabase%20PostgreSQL%20%2B%20PostGIS-3ECF8E?logo=supabase)](https://supabase.com)
[![Serverless](https://img.shields.io/badge/Serverless-Vercel%20Node.js-000000?logo=vercel)](https://vercel.com)
[![Voice AI](https://img.shields.io/badge/Voice%20AI-Twilio%20%2B%20Gemini%20TTS%20%2F%20NLU-F22F46?logo=twilio)](https://www.twilio.com)
[![WhatsApp](https://img.shields.io/badge/WhatsApp-Meta%20Cloud%20API%20v19-25D366?logo=whatsapp)](https://developers.facebook.com)

> **Mission:** Coordinate life-saving blood donations across **every city, town, village, and pincode in India** in under 90 seconds by synchronizing a Flutter App/Web Portal, an official WhatsApp Bot (`+91 90524 93747`), and an empathetic Multilingual AI Voice Coordinator (**Priya** on `+1 570 388 1774`) over one unified **Supabase PostgreSQL/PostGIS** database.

---

## 📑 Table of Contents

1. [System Topology & Live Endpoints](#1-system-topology--live-endpoints)
2. [Core Domain Rules & Clinical Constants](#2-core-domain-rules--clinical-constants)
3. [App Startup & Home Hub (`/`) Decision Tree](#3-app-startup--home-hub--decision-tree)
4. [Emergency Blood Requester Journey (`/group` → `/live/:id` & `/b`)](#4-emergency-blood-requester-journey-group--liveid--b)
5. [Volunteer Donor Journey (`/donor/onboarding`, `/donor`, `/donor/ticket/:id`)](#5-volunteer-donor-journey-donoronboarding-donor-donorticketid)
6. [Blood Bank Staff Console (`/bank`)](#6-blood-bank-staff-console-bank)
7. [Executive Admin Command Center (`/admin`)](#7-executive-admin-command-center-admin)
8. [WhatsApp AI Concierge & Interactive State Machine (`api/webhook.js`)](#8-whatsapp-ai-concierge--interactive-state-machine-apiwebhookjs)
9. [Low-Latency Multilingual Voice AI Engine (`api/voice-inbound.js` & `api/voice-donor-outbound.js`)](#9-low-latency-multilingual-voice-ai-engine-apivoice-inboundjs--apivoice-donor-outboundjs)
10. [Dual-Channel Dispatch, Cross-Channel Sync & Self-Request Guard](#10-dual-channel-dispatch-cross-channel-sync--self-request-guard)
11. [Pan-India Geolocation & OpenStreetMap Blood Bank Discovery](#11-pan-india-geolocation--openstreetmap-blood-bank-discovery)
12. [Supabase Schema, Key RPCs, Governance & DPDP Compliance (`0001`–`0024`)](#12-supabase-schema-key-rpcs-governance--dpdp-compliance-00010024)
13. [Environment Configuration, Deployment & Dashboard Webhooks](#13-environment-configuration-deployment--dashboard-webhooks)
14. [Repository Structure & Verification Commands](#14-repository-structure--verification-commands)

---

## 1. System Topology & Live Endpoints

BloodNorms synchronizes **four live interfaces** in real time so a request started on the Web immediately reaches donors via WhatsApp and Phone Calls, and any donor confirmation or cancellation in one channel instantly updates every other channel:

```mermaid
flowchart TB
    subgraph Clients["Client Interfaces"]
        W["Flutter Web / Mobile App\n(GoRouter + Riverpod)"]
        WA_U["WhatsApp User\n+91 90524 93747"]
        CALL_U["Phone Caller / Donor\n+1 570 388 1774"]
    end

    subgraph Edge["Vercel Serverless API (/api)"]
        WH["/api/webhook\n(Meta WhatsApp Gateway)"]
        VI["/api/voice-inbound\n(Inbound Call AI + /?tts=1 WAV)"]
        VO["/api/voice-donor-outbound\n(Outbound Donor Call AI)"]
        DD["/api/donor-dispatch\n(Dual Fanout + Sync Engine)"]
        EC["/api/emergency-concierge\n(Request + Geocode + Overpass Proxy)"]
    end

    subgraph AI_Geo["External AI, Telecom & Maps"]
        GEM["Gemini Models\nNLU: gemini-3.5-flash-lite (~0.7s)\nTTS: gemini-3.8-flash-lite-tts (Aoede WAV)\n(+ gemini-flash-lite-latest & OpenRouter fallback)"]
        META["Meta WhatsApp Cloud API\n(Graph v19.0)"]
        TW["Twilio Programmable Voice\n(Speech STT + Hints + REST Call Cancel)"]
        OSM["OpenStreetMap\nNominatim + Overpass API"]
    end

    subgraph DB["Supabase Backend (PostgreSQL + PostGIS)"]
        PG["Tables, RLS, RPCs\n0001..0024 Migrations"]
        RT["Supabase Realtime\n(requests, request_contacts)"]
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

    DD -->|"Parallel dispatch + warmTts"| META
    DD -->|"Create & cancel calls"| TW
    EC --> OSM
    VI & VO --> GEM
    DD & WH & VI & VO & EC --> PG
```

### Live Production Endpoints (`AppConstants` & `.env`)
- **Web App & API Base:** `https://bloodnorms.vercel.app` (`vercel.json` rewrites non-`/api/` paths to `/index.html` for Flutter Web SPA routing)
- **Supabase Backend:** `https://ixrborkhofxlxbedpang.supabase.co`
- **Official WhatsApp Bot:** `+91 90524 93747` (`whatsappBotPhone = '919052493747'`)
- **Twilio Voice AI Coordinator:** `+1 570 388 1774` (`twilioVoicePhone = '+15703881774'`)
- **24/7 Emergency Support Helpline:** `+91 98494 97911` (`supportPhone = '+919849497911'`)
- **National Ambulance Shortcut:** `108` (`ambulanceEmergency = '108'`)

---

## 2. Core Domain Rules & Clinical Constants

Defined in `lib/shared/constants/app_constants.dart`, `blood_groups.dart`, `rings.dart`, and mirrored in `api/_lib/`:

### 2.1 Donor Eligibility & Cooldown Rules
- **Age Limits:** `18` to `65` years (`minDonorAge = 18`, `maxDonorAge = 65`).
- **Minimum Weight:** `45.0 kg` (`minDonorWeightKg = 45.0`). UI clinical guidance notes `45–55 kg` donors give `350 ml` units and donors above `55 kg` give `450 ml` units.
- **Zero Post-Acceptance Waiting Period:** `maleCoolingMonths = 0`, `femaleCoolingMonths = 0`, `minHoursBetweenRequests = 0`, `maxRequestsIn7Days = 999`, `defaultMonthlyCap = 999`. Accepting an emergency blood request **never locks out or hides subsequent requests** across the Flutter App, WhatsApp, or Voice AI calls.
- **Pan-India Bounding & Centroid Guard:** Valid Indian latitude range `6.0..38.0` and longitude `68.0..98.0`. Pre-GPS center `20.5937, 78.9629` is treated strictly as "unresolved" so donor queries and blood bank lookups never fall back to fake/wrong-city coordinates.

### 2.2 Blood Group Compatibility Matrix (`BloodGroup.canDonateTo`)

| Donor Group | Can Donate To (When `allow_compatible = true`) | Family Color Token |
|---|---|---|
| `O-` | **All 8 groups** (`O-`, `O+`, `A-`, `A+`, `B-`, `B+`, `AB-`, `AB+`) | Red (`#FF3B30`) |
| `O+` | `O+`, `A+`, `B+`, `AB+` (all positive groups) | Red (`#FF3B30`) |
| `A-` | `A-`, `A+`, `AB-`, `AB+` | Blue (`#0A84FF`) |
| `A+` | `A+`, `AB+` | Blue (`#0A84FF`) |
| `B-` | `B-`, `B+`, `AB-`, `AB+` | Green (`#30B45A`) |
| `B+` | `B+`, `AB+` | Green (`#30B45A`) |
| `AB-` | `AB-`, `AB+` | Purple (`#AF52DE`) |
| `AB+` | `AB+` | Purple (`#AF52DE`) |

> **Option Branch:** Turning **`Allow Compatible Blood Groups` OFF** (`allowCompatible = false`) restricts donor alerts and live radar visibility strictly to exact `donorBg == recipientBg`. WhatsApp and Voice AI requests default `allow_compatible = true`. On Web, `RequestFlowState.allowCompatible` starts `false` unless toggled ON in Step 5 (`/details`).

### 2.3 Search Rings, Gates & Wave Windows (`SearchRings`)
- **Concentric Ring Steps (km):** `0.5, 1.0, 2.0, 3.0, 5.0, 10.0, 15.0, 20.0, 30.0, 40.0, 50.0, 70.0, 90.0, 100.0`
- **Telephony Outbound Gates:** `70.0`, `90.0`, `100.0` km
- **Wave Durations:** `now` → `3 min` · `within_6h` → `8 min` · `within_24h` → `20 min` · `planned` → `60 min`
- **Live Dispatch Defaults:** New requests start at `current_ring_km = 30.0` km, `WAVE_FANOUT_LIMIT = 5` donors per dispatch wave, and `MAX_ACTIVE_DONORS_TARGET = 3` confirmed donors.

---

## 3. App Startup & Home Hub (`/`) Decision Tree

### 3.1 Initialization & Declarative Routes (`lib/app/router.dart`)
1. `main.dart` initializes Flutter bindings, optionally loads `.env` only when `--dart-define=USE_DOTENV=true` (web builds never embed server secrets), and connects `SupabaseService`.
2. `BloodNormsApp` applies a **Light-Only Clinical Theme** (`ThemeMode.light`), `ConnectivityBanner`, and multi-locale `AppLocalizations` (`en`, `hi`, `te`).
3. **Complete Route Table:**
   - `/` → `HomeScreen`
   - `/group` → `BloodGroupScreen` (Step 1)
   - `/units` → `UnitsUrgencyScreen` (Step 2)
   - `/location` → `LocationPickerScreen` (Step 3)
   - `/banks` → `BanksListScreen` (Step 4, supports `?lat=&lng=&place=&bg=`)
   - `/details` → `RequestDetailsScreen` (Step 5)
   - `/review` → `ReviewSendScreen` (Step 6)
   - `/live/:id`, `/track/:id`, `/r/:id` → `LiveTrackingScreen(requestId: id)` (Step 7)
   - `/b` → `PublicBanksScreen` (Standalone directory, supports `?lat=&lng=&place=&bg=`)
   - `/donor` (Home tab), `/donor/alerts` (Alerts tab), `/donor/camps` (Camps tab), `/donor/profile` (Profile tab) → `DonorHomeScreen` (supports `?donorId=...` deep link from WhatsApp/Voice pass)
   - `/donor/onboarding` → `DonorOnboardingScreen`
   - `/donor/ticket/:id` → `DonorTicketScreen`
   - `/bank` → `BankConsoleScreen`
   - `/admin` → `AdminConsoleScreen`
   - Any unknown path → `NotFoundScreen`

### 3.2 `HomeScreen` (`/`) User Choices & Outcomes

```mermaid
flowchart TD
    Start["HomeScreen Loads (/)"] --> CheckReq{"SharedPreferences has\nactive_request_id?"}
    CheckReq -->|No| StandardHome["Render HeroCard + Assist + ActionCards"]
    CheckReq -->|Yes| FetchReq["Fetch request row + subscribe Realtime"]
    FetchReq --> IsSearching{"status == 'searching'?"}
    IsSearching -->|Yes| ShowActive["Show ActiveEmergencyCard\n(Contacted, Agreed, Radius km)"]
    IsSearching -->|No| ShowClosed["Show ClosedRequestBanner\n(Dismiss clears active_request_id)"]

    ShowActive -->|Tap 'View Live Map'| Live["Navigate -> /live/:id"]
    ShowActive -->|Tap 'Stop'| StopDlg["StopEmergencySearchDialog\nConfirm -> closeRequest('cancelled_by_requester') + clear storage"]

    StandardHome & ShowActive -->|Tap 'Find Blood Now'| HeroTap{"Active status\n== 'searching'?"}
    HeroTap -->|Yes| ConflictDlg["ActiveRequestConflictDialog:\n• VIEW ACTIVE -> /live/:id\n• START NEW -> reset() -> /group"]
    HeroTap -->|No| GoGroup["Navigate -> /group"]
```

- **Top Bar Drawer (`≡`):** Opens `HomeNavigationDrawer` with direct navigation to:
  - **Services:** *Request Blood* (`/group`), *Become a Donor* (`/donor`), *Blood Banks Directory* (`/b`), *Donation Camps* (`/donor/camps`), *My Donor Pass* (`/donor/profile`).
  - **Staff & Governance:** *Blood Bank Console* (`/bank`), *Super Admin Console* (`/admin`).
- **Top Bar Language Picker:** Opens `showLanguagePickerModal` offering **`English`** (`en`), **`తెలుగు (Telugu)`** (`te`), and **`हिंदी (Hindi)`** (`hi`), updating all UI strings live.
- **Immediate Assistance Cards:**
  - **`WhatsApp` Card:** Opens `https://wa.me/919052493747?text=Hi`. If external URL launch isn't available on the device, opens `WhatsAppAssistant` modal displaying `+91 90524 93747` and `+91 98494 97911`.
  - **`Call Helpline` Card:** Opens `showHelplineCallDialog`: **`Call 108`** (National Ambulance) or **`Desk Helpline`** (`tel:+919849497911`).
- **Action Cards:**
  - **`Become a Donor`:** Checks `SharedPreferences` `'current_donor_id'`. Present → `/donor`; absent → `/donor/onboarding`.
  - **`Find Blood Camps`:** Direct route to `/donor/camps`.

---

## 4. Emergency Blood Requester Journey (`/group` → `/live/:id` & `/b`)

### Step 1 — Blood Group Selection (`/group` · `BloodGroupScreen`)
- **Option A — Select any of 8 `BloodGroupTile` pills** (`A+`, `A-`, `B+`, `B-`, `AB+`, `AB-`, `O+`, `O-`): Updates `globalRequestFlow.setBloodGroup(bg)`, enables **`Continue`** → pushes `/units`.
- **Option B — Tap `Don't know the group?`:** Opens `showBloodGroupHelpSheet` explaining exact group matching, offering **`Search Blood Banks Now`** (`/b`) or **`Back`**.
- `Continue` stays disabled while `_selected == null`.

### Step 2 — Units, Urgency & Component (`/units` · `UnitsUrgencyScreen`)
- **Units (`QuantityStepper`):** Select **`1`** to **`10`** units (clamped `1..10`).
- **Urgency Level (`SegmentedPicker`):**
  - **`NOW`** (`now`) → 3-minute wave window
  - **`6 HOURS`** (`within_6h`) → 8-minute wave window
  - **`24 HOURS`** (`within_24h`) → 20-minute wave window
- **Blood Component (`showBloodComponentPickerSheet`):** **`Whole blood`** (`whole_blood`), **`Red cells`** (`red_cells`), **`Platelets`** (`platelets`), or **`Plasma`** (`plasma`).
- **`Continue`** → pushes `/location`.

### Step 3 — Hospital / Area Location (`/location` · `LocationPickerScreen`)
- **Auto GPS on Open:** If location still equals the India centroid (`20.5937, 78.9629`), invokes `_useMyLocation()` once mounted.
- **4 Ways to Set Location:**
  1. **Search Box (`Search hospital, city, or 6-digit pincode`):** Uses `LocationService.searchPlace(query)` — Indian 6-digit pincode queries Nominatim postal endpoint; free-text queries Nominatim `countrycodes=in`; falls back transparently to backend CORS-free proxy `GET /api/emergency-concierge?action=geocode&q=...`. Unmatched queries display a helpful SnackBar without faking a location.
  2. **8 Quick City Chips:** `Hyderabad`, `Bengaluru`, `Chennai`, `Mumbai`, `Delhi`, `Visakhapatnam`, `Vijayawada`, `Rajahmundry`.
  3. **Tap Anywhere on Interactive OpenStreetMap:** Drops red pin at tapped `(lat, lng)` and reverse-geocodes neighborhood/city/pincode.
  4. **`Use My Location` GPS Icon:** Requests device `Geolocator` fix and reverse-geocodes it.
- **`Continue`** → pushes `/banks`.

### Step 4 — Nearby Blood Banks Check (`/banks` & Public Directory `/b`)
Both `BanksListScreen` (`/banks`) and `PublicBanksScreen` (`/b`) show:
- Top Search Bar + GPS re-center button + Interactive OpenStreetMap (`FlutterMap`) with red user pin and clickable hospital markers (`Icons.local_hospital_rounded`).
- **Card Actions:** Tap card/pin to highlight (`_selectedBankIndex`); tap **`Call`** to dial `tel:...`.
- **Pan-India Bank Cascade (`BloodBankService.getNearestBanks`):** Rejects national centroid and results `> 100 km`, running:
  1. `find_nearby_banks_with_stock` RPC (`50 km` default, Haversine-checked `<= 100 km`)
  2. `nearest_banks` RPC (`100 km` max)
  3. Direct `blood_banks` Haversine query (`<= 100 km`)
  4. **Automatic Live OpenStreetMap Fallback:** Whenever **no verified partner bank exists within `25 km`**, fetches live real-world blood banks from `LocationService.findExternalBloodBanksNearby` (`/api/emergency-concierge?action=nearby_banks` → Overpass primary + Overpass Kumi mirror + Nominatim bounded fallback), sorts nearest-first, and displays *"Discovered via OpenStreetMap — call directly to confirm availability"*.
- **Bottom CTAs:**
  - On `/banks`: **`Search Verified Donors`** — if a bank card was highlighted and `hospitalName` is empty, pre-fills `hospitalName` & `area`, then pushes `/details`.
  - On `/b`: **`Need Blood`** (`/group`) + **`WhatsApp AI`** (`wa.me/919052493747?text=Hi`).

### Step 5 — Patient & Contact Details (`/details` · `RequestDetailsScreen`)
- **Hospital Name** (*Required* — pre-filled + quick-fill chips of up to 5 nearest banks)
- **Patient First Name** (*Required*)
- **Your Mobile Number** (*Required*, validated `>= 10` digits, auto-normalized `+91` for 10-digit input)
- **`Allow Compatible Blood Groups` Switch** (ON = compatible groups; OFF = exact match only)
- **Optional Note for Donors** (stored in `requests.message_text` only when non-empty)
- **`Continue`** → writes `globalRequestFlow` and pushes `/review`.

### Step 6 — Review & Broadcast Dispatch (`/review` · `ReviewSendScreen`)
1. `ReviewSummaryCard` summarizes Blood Group, Units, Component, Urgency, Hospital, Patient, Contact, Compatibility toggle, Optional Note, and Clinical Safety Notice.
2. Tapping **`Send Alert`** executes `BloodRequestService().createRequest()`:
   - Geocodes unresolved centroid coordinates via `LocationService.searchPlace`.
   - Inserts active `requests` row (`status: 'searching'`, `current_ring_km: 30.0`, `origin: 'web'`).
   - Attempts Supabase `dispatch_request_to_donors` (when authenticated), then invokes `POST /api/donor-dispatch` (`BackendDispatchClient.triggerDispatch(reqId, radiusKm: 30.0)`) under `service_role` to fan out WhatsApp + Twilio Voice calls.
   - Persists `active_request_id` in `SharedPreferences` and opens `/live/$reqId`.
   - **On failure:** Displays `Broadcast Error` `AlertDialog` with exact error details and **`Retry`** button.

### Step 7 — Live Tracking Radar (`/live/:id`, `/track/:id`, `/r/:id`)
Driven in real time by `LiveTrackingController`:
1. **Realtime + Combined Nearby Donor Visibility:**
   - Subscribes to `streamRequest(requestId)` and `streamRequestContacts(requestId)`.
   - Merges `getRequestContacts(..., excludePhone: requesterPhone)` with `findNearbyDonors(..., excludePhone: requesterPhone, redactPhone: true)`.
   - Filters out declined/ineligible/cancelled rows AND enforces **Self-Request Guard** (`PhoneUtils.isSamePhone`), deduplicates by `donorId`, and sorts accepted donors before waiting nearby donors.
2. **Header Toggle (`Radar View` vs `Map View`):**
   - **`Map View` (`LiveTrackingMapView`):**
     - **Center Red Pulsing Pin:** Hospital / emergency location.
     - **White Hospital Pins:** Nearby partner & OSM blood banks.
     - **Awaiting Matching Donors (`!d.isAccepted`):** Rendered **faded (`Opacity(0.45)`)** in muted grey (`Icons.person_rounded`); tapping opens `showDonorPrivacyNotice` (phone stays hidden).
     - **Confirmed Donors (`d.isAccepted`):** Rendered **crisp full opacity (`1.0`)** in emerald green (`#10B981`); tapping offers direct call.
     - **Floating Pill Summary:** Shows `"<Name> accepted your request"` / `"X of Y accepted"` once confirmed, or `"N matching donor(s) nearby · awaiting response"` while awaiting acceptance.
   - **`Radar View`:** Concentric animated radar visualization scaled to ring radius.
3. **Donor Cards (`LiveTrackingDonorsSection` + `LiveTrackingDonorCard`):**
   - Header displays `"agreed/needed"` progress plus `"N nearby"` chip.
   - **Confirmed Donors:** Full-brightness white card, green checkmark border, `Confirmed` badge, Name, Blood Group, Distance (`km away`), Gender, Age, and **`Share`** (clipboard), **`Call`** (`tel:` or phone dialog), **`WhatsApp`** buttons.
   - **Matching Nearby Donors Awaiting Confirmation:** Displayed under *"Matching donors nearby (N) — shown faded until accepted"* at **`Opacity(0.48)`**, showing **Name**, **Blood Group**, **Distance (`km from hospital`)**, and **`Waiting to accept`** pill with phone masked (`phoneRevealed: false`).
4. **Nearest Blood Banks Section:** Up to 5 nearest verified/OSM banks with 1-tap `Call Blood Bank`.
5. **Bottom Action Bar Choices (`LiveTrackingBottomBar`):**
   - When closed (`isClosed`): **`Return to Home`** (`/`).
   - When active:
     - **`Got Blood`** → `showGotBloodSheet`:
       1. **`Found stock at blood bank (+3 trust)`** → closes request (`'Found stock at bank'`) → `showRequestCompletedDialog`.
       2. **`Connected with donor via BloodNorms`** → opens 6-digit PIN keypad (`showLiveTrackingCodeSheet`) → `confirmBankDonation` RPC → `showDonationConfirmedDialog`.
       3. **`Bank stock was incorrect (-8 trust)`** → closes request (`'Bank stock was missing'`) → `showRequestCompletedDialog`.
       4. **`Cancel`** → closes modal.
     - **`Stop`** → `showStopSearchDialog`: **`Keep Searching`** vs **`Stop Search`** (cancels request, marks `request_contacts` `'cancelled'`, and calls `BackendDispatchClient.triggerStop` to end ringing Twilio calls).

---

## 5. Volunteer Donor Journey (`/donor/onboarding`, `/donor`, `/donor/ticket/:id`)

### 5.1 Entry Gate (`DonorHomeScreen`)
- Reads `'current_donor_id'` from `SharedPreferences` (or `?donorId=...` deep link sent on WhatsApp/Voice completion).
- If found: saves session, loads donor record + active matching alerts.
- If missing: redirects cleanly to `/donor/onboarding`.

### 5.2 8-Stage Donor Onboarding Wizard (`/donor/onboarding` · `DonorOnboardingScreen`)

| Stage | Title | User Options & Fields | Branching & Validation Rules |
|---|---|---|---|
| **0** | `Mobile Verification` | Enter 10+ digit mobile number | Queries `findDonorByPhone`. If existing donor found (even from WhatsApp/Voice): offers **`Open Donor Portal`** vs **`Register New`**. |
| **1** | `Email Registration` | Optional email address | Used for certificates; blank is allowed. |
| **2** | `Donor Charter & Consents` | 6 switches + **`Agree All / All Agreed`** quick pill | Covers triage calls/WhatsApp, contact reveal on accept, 100% free donation, clinical fitness exam, age `18–65` & weight `>= 45 kg`, DPDP Act 2023 rights. All 6 required. |
| **3** | `Basic Profile & Weight` | **Full Name**, **Gender** (`Male` / `Female` / `Other`), **Age** (`18–65`), **Weight** (`>= 45 kg`) | **Gender filters Stage 5 questions!** Age `<18` / `>65` or weight `<45 kg` stops with NBTC guidance notice. |
| **4** | `Blood Group Selection` | 8 blood group pills + **`Willing for Platelets (Apheresis)?`** Switch | Defaults to `O+` & platelets `true`. |
| **5** | `Health Quick-Check` | Checklist + **`None Apply — I Am Healthy & Fit`** 1-tap shortcut | **7 items for Male / Other**; **8 items for Female** (includes *Currently pregnant or breastfeeding an infant*, `femaleOnly: true`). **`None Apply`** sets all clear and proceeds; any flagged item sets `health_clear = false`, `state = 'paused'`, `is_away = true`. |
| **6** | `Location & Travel Range` | **`Use GPS`**, **City/Town** + 8 quick chips, **Area/Pincode**, **Radius** (`3, 5, 10, 25, 50, 100 km`) | Geocodes via Nominatim/GPS, persists to `donors` + `donor_location`, stores `'current_donor_id'`. |
| **7** | `Donor Activation` | Confirmation summary card | **`Done`** navigates to `/donor`. |

### 5.3 Donor Portal Tabs (`/donor`, `/donor/alerts`, `/donor/camps`, `/donor/profile`)

- **Tab 0 — Home (`DonorHomeTabView`):**
  - **Availability Toggle (`DonorStatusAvailabilityCard`):** Switching OFF opens `showDonorPauseSheet` (**`Pause for 7 days`**, **`Pause for 30 days`**, **`CANCEL`**); switching ON restores `state = 'active'` immediately.
  - Shows donation impact milestones and shortcut to active pass or alerts tab.
- **Tab 1 — Emergency Alerts (`DonorAlertsScreen` + `DonorAlertService`):**
  - Loads active `requests` (`status = 'searching'`).
  - Excludes requests where this donor already holds a terminal/active contact status (`accepted`, `on_the_way`, `arrived`, `donated`, `declined`, `ineligible`), enforces **Self-Request Guard** (`requester_phone` matching either `donor.phone` or `donor.whatsapp_number`), verifies blood compatibility & distance `<= max(maxRadiusKm, 50 km)`, and sorts nearest-first with **zero 90-day post-acceptance waiting ban**.
  - **`Accept`:** Re-checks self-request guard, generates 6-digit `donation_code`, saves `request_contacts` (`status: 'accepted', confirmed_channel: 'app'`), triggers `BackendDispatchClient.triggerAcceptSync`, and opens `/donor/ticket/:id`.
  - **`Decline`:** Dismisses card.
  - Also renders past verified donations and active/completed donor passes below.
- **Active Donor Pass (`/donor/ticket/:id` · `DonorTicketScreen`):**
  - Subscribes to `streamRequest(reqId)`: if cancelled, swaps header for `DonorCancelledBanner` and marks code `VOID`.
  - While active: displays **`OFFICIAL DONOR PASS`** (`DonorPassCard`) with 6-digit code, Hospital/Area, Blood Group, Requester Name/Phone, **`Call Requester`**, and **`Navigate in Maps`**.
- **Tab 2 — Blood Camps (`DonorCampsScreen`):** Filter by City (`All` + 9 cities) & Radius (default `100 km`), **`Join / Registered`** RSVP toggle (`camp_signups`), **`Directions`** sheet, and **`View All`** reset CTA.
- **Tab 3 — Profile & DPDP Rights (`DonorProfileScreen`):**
  - **`Location & Alert Preferences`:** Update City (10 quick chips/text), Area, Max Travel Radius (`3..50 km`), and **`Out of station` switch** (`is_away`) — re-geocodes & syncs `donors` + `donor_location`.
  - **`Update Registration Details`:** Opens `/donor/onboarding`.
  - **Milestone Ladder (`DonorMilestoneService`):** `1` 🥉 *Bronze Hero*, `3` 🥈 *Silver Guardian*, `5` 🥇 *Gold Lifesaver*, `10` 💎 *Platinum Savior*, `25` 👑 *Centurion Lifesaver* with clickable certificates.
  - **DPDP Act 2023 Controls:** **`Export Data`** (`showDonorExportDialog`), **`Delete My Account`** (`deleteDonor` deletes `donor_location`, `camp_signups`, `donors` and clears session), **`Sign Out`** (clears local session only).

---

## 6. Blood Bank Staff Console (`/bank`)

`BankConsoleScreen` organizes staff operations across 5 tabs:
1. **Stock (`StockTabView`):** Switch active partner bank (`showBankSelectorSheet`), filter component (`Whole`, `Red cells`, `Platelets`, `Plasma`), adjust any of 8 blood group unit counters (`+/-`), tap **`ALL SAME`** or **`Save Stock`** → invokes `bank_set_stock` RPC & writes `bank_stock_history`.
2. **Confirm Donation (`ConfirmDonationTabView`):** 6-digit **`PinKeypad`** auto-submits `bank_confirm_donation(p_code)` (logs `donations`, increments donor's `donations_count`, unlocks milestone badges, updates `request_contacts` & `bank_stock`); **`Not Donated / Deferred`** opens `showReasonForNotDonatingSheet` (`Medical Deferral (Doctor decision)` / `Did Not Come / Cancelled` / `Cancel`) reopening search.
3. **Expected Donors (`ExpectedDonorsTabView`):** Privacy-safe ETA arrival board (**BR-24**: first name, blood group, ~ETA minutes, status pill only — no personal phone numbers exposed).
4. **Camps (`BankCampsTabView`):** **`+` / `Schedule Drive`** (`showScheduleCampDialog` with 11 cities, capacity `50..500`, radius `5..25 km`) + per-camp **`Check-In`** (`bank_check_in_camp_attendee`), **`Roster`** (`camp_signups`), and **`Broadcast`**.
5. **More (`BankMoreTabView`):** Operating hours (`Open 24 Hours · 7 Days`), staff summary, Trust Score badge, and **`Exit Console`** (`/`).

---

## 7. Executive Admin Command Center (`/admin`)

Driven by `AdminConsoleController` (`AdminSidebarNavigationTree`, `AdminWorkspaceRouter`):

| Group | View ID | Capabilities & Actions |
|---|---|---|
| **Direct Top Items** | `dashboard` | `DashboardCockpitView`: KPI cards, active crises quick widen/close, navigation shortcuts. |
| | `crisis_radar` | `CrisisRadarView`: Live `searching` emergencies with **Call Requester**, **Widen Search (`+2 km`)** (`widenRequest` + `/api/donor-dispatch` `widen`), and **Resolve Crisis** (`closeRequest('admin_closed')`). |
| | `needs_human` | `NeedsHumanView`: Stalled/flagged emergencies needing operator follow-up. |
| **Broadcast Center** | `broadcast_dispatch` | `BroadcastDispatchView`: City selector, Channel (**`WhatsApp Business (Meta)`** or **`SMS Broadcast (Twilio)`**), Radius slider (`1..50 km`), **`Respect donor travel preferences`**, Title & Message. **Reaching `> 200` donors requires `showFourEyesApprovalDialog` (`approvals_queue`)**. |
| | `broadcast_audience` | `BroadcastAudienceView`: Eligible vs suppressed counts & estimated INR cost (`preview_broadcast_audience`). |
| | `broadcast_history` | `BroadcastHistoryView`: Historical dispatch campaigns. |
| **AI Voice Studio** | `voice_simulator` | `VoiceSimulatorView`: EN/TE/HI utterance tester & 1–5 star quality ratings (`simulateAITriageResponse`). |
| | `voice_prompts` | `VoicePromptsView`: Clinical prompt rules (`v2.4-live`, blood/unit check first, zero diagnostics, zero DB audio/transcript storage). |
| | `voice_safety` | `VoiceSafetyView`: Daily Voice Minutes gauge (`60` min cap + keypad failover circuit breaker). |
| **WhatsApp Comms** | `whatsapp_bot` / `whatsapp_templates` / `whatsapp_telecom` | Connection badge, runtime credentials, template previews, INR rate cards. |
| **Camps & Banks** | `camps_list` / `camps_create` / `banks_directory` / `banks_stock` | Manage drives & adjust 8-group stock directly (`adjustBankStockQuick`). |
| **Donors & Shield** | `donors_list` / `donors_location` / `hospitals_list` / `requester_shield` / `community_partners` | Donor roster & distribution card (`DonorsLocationDistributionCard`), pause/unpause, requester frequency risk score (`0..100`) & **`Block` / `Unblock`**. |
| **Governance** | `approvals_queue` / `data_exports` / `dpdp_registry` | Four-Eyes **Approve / Reject** (`decide_approval_request`), watermarked CSV exports (`create_data_export` with formula-injection sanitization; health answers excluded), DPDP request log. |
| **Platform Settings** | `settings_killswitch` / `settings_algorithm` / `settings_safety` / `settings_audit` | **Master Killswitch** (`app_settings.kill_switch`), live algorithm ring metrics (Cooldown: `None`), safety desk, and immutable `audit_logs`. |

---

## 8. WhatsApp AI Concierge & Interactive State Machine (`api/webhook.js`)

### 8.1 Webhook Routing & Priority
- **`GET /api/webhook`:** Verifies Meta Cloud API subscription (`hub.mode === 'subscribe'` & `hub.verify_token === 'bloodnorms_wa_verify'` or env `WHATSAPP_WEBHOOK_VERIFY_TOKEN`).
- **`POST /api/webhook`:**
  1. **Delivery Status Events (`statuses[0]`):** Logs delivery/error telemetry to `message_events` with masked phone.
  2. **Inbound Messages (`messages[0]`):**
     - **Priority 1 — `handleDonorResponse(from, message)` (`api/donor-dispatch.js`):** Intercepts live alert button clicks (`btn_accept_`, `btn_eligible_`, `btn_decline_`, `btn_not_eligible_`) and text replies (`CAN DONATE`, `NOT AVAILABLE`, `I AM FIT`, Telugu/Hindi keywords) before entering concierge onboarding.
     - **Priority 2 — `handleUserInteraction(message, from)` (`api/ai-responder.js`):** Runs session-backed menu & intake (`inbound_sessions` key `wa:+91...`, 60-min rolling TTL).

### 8.2 Complete WhatsApp Interactive Flow

```mermaid
stateDiagram-v2
    [*] --> awaiting_role: "Hi / Hello / Namaste / Menu / Start"
    awaiting_role --> donor_email: Tap "Become a Donor" (btn_role_donor)
    awaiting_role --> awaiting_blood_group: Tap "Need Blood" (btn_role_need_blood)
    awaiting_role --> awaiting_location: Direct Blood Group typed (e.g. "O+")
    awaiting_role --> awaiting_blood_group: Direct GPS Pin sent

    state "Donor Onboarding (7 Steps)" as DonorFlow {
        donor_email --> donor_consents: Valid Email or btn_donor_skip_email
        donor_consents --> cancelled: Tap Cancel / "No"
        donor_consents --> donor_name: Tap "Agree All (6/6)" / "Yes"
        donor_name --> donor_age: Name >= 2 chars
        donor_age --> ineligible_age: Age < 18 or > 65
        donor_age --> donor_gender: Age 18..65
        donor_gender --> donor_weight: Male / Female / Other
        donor_weight --> ineligible_weight: Weight < 45 kg
        donor_weight --> donor_blood_group: Weight >= 45 kg
        donor_blood_group --> donor_platelets: 1 of 8 groups selected
        donor_platelets --> donor_health: Willing / Whole Blood Only
        donor_health --> donor_city: All Clear OR Flagged (health_clear=false -> paused)
        donor_city --> donor_radius: GPS Pin / Geocoded Area + City
        donor_radius --> donor_completed: Snap radius [3,5,10,25,50,100] -> Save DB + Digital Card
    }

    state "Need Blood Concierge (3 Steps)" as ReqFlow {
        awaiting_blood_group --> awaiting_location: btn_req_bg_* or typed group
        awaiting_location --> awaiting_choice: GPS Pin OR Nominatim/Pincode resolved
        awaiting_choice --> awaiting_blood_group: Tap "Change Blood Group"
        awaiting_choice --> awaiting_details: Tap "Alert Donors Now" / "Yes"
        awaiting_details --> search_active: Parse Name/Age/Reason/Units -> Create request + Dispatch
        search_active --> search_completed: Tap "Stop Searching" (btn_search_stop_*)
        search_completed --> search_active: Tap "Search More" (btn_search_more_*)
    }

    [*] --> opted_out: Reply "STOP" / "ఆపండి" / "रोकें"
```

- **Global Opt-Out:** **`STOP`**, **`ఆపండి`**, or **`रोकें`** sets `opted_out`; sending `Hi` reactivates.
- **Swap Blood Group Mid-Search (`awaiting_choice`):** Tapping **`Change Blood Group`** clears only `slots.blood_group` while keeping `slots.location` so the new group immediately recalculates nearby blood banks without re-typing the hospital/city.
- **Meta Format Guard & 24h Window Fallback (`whatsapp-sender.js`):** Caps interactive replies to `3` buttons (20-char titles) and `10` list rows (24-char titles); automatically falls back to `WHATSAPP_ALERT_TEMPLATE_NAME` on error `131047` / `131026`.

---

## 9. Low-Latency Multilingual Voice AI Engine (`api/voice-inbound.js` & `api/voice-donor-outbound.js`)

BloodNorms runs **zero `"Press 1 / Press 2"` keypad IVRs**. Calls are conducted by **Priya**, an empathetic AI coordinator speaking **English (`en-IN`)**, **Hindi (`hi-IN`)**, and **Telugu (`te-IN`)**.

### 9.1 Fast Human Audio Synthesis & Recognition (`api/_lib/twilio.js`)
1. **Primary Natural Human WAV TTS (`synthesizeHumanSpeechWav` on `GET /api/voice-inbound?tts=1`):**
   - For prompt strings `<= 450` chars (`GEMINI_API_KEY` set and `TWILIO_VOICE_MODE !== 'say'`), `<Play>` points to an HMAC-SHA256 signed URL (`/api/voice-inbound?tts=1&lang=...&t=...&sig=...`, verified with timing-safe `verifyTtsSig`).
   - Invokes **`gemini-3.8-flash-lite-tts`** (fallback **`gemini-2.5-flash-preview-tts`**) with voice **`Aoede`**, packs raw 24 kHz 16-bit mono PCM into a **44-byte RIFF/WAV buffer**, caches it in warm container memory (`TTS_WAV_CACHE`), and serves `Cache-Control: public, max-age=604800, s-maxage=604800` so edge CDN and container cache serve repeated prompts in `0 ms`.
   - **Ring-Time Pre-Warming (`warmTts`):** When `donor-dispatch.js` dials an outbound donor call, it pre-warms Turn-0 WAV audio non-blockingly while the phone rings so Priya speaks instantly the moment the donor answers.
2. **Automatic `<Say>` Fallback (`voiceForLanguage`):**
   - Engages automatically if `GEMINI_API_KEY` is absent, TTS returns `503`, `TWILIO_VOICE_MODE=say`, or URL limits exceed 1900 bytes:
     - `en-IN` → `Google.en-IN-Chirp3-HD-Aoede` (`TWILIO_VOICE_EN`)
     - `hi-IN` → `Google.hi-IN-Chirp3-HD-Kore` (`TWILIO_VOICE_HI`)
     - `te-IN` → `Google.te-IN-Chirp3-HD-Aoede` (`TWILIO_VOICE_TE`)
3. **Adaptive Speech `<Gather>` (`gatherTwiml`):**
   - Uses `input="speech"`, `speechModel="default"`, `timeout="7"`, dynamic per-step STT **`hints`** (blood groups, cities, Telugu/Hindi keywords), and **`speechTimeout="1"`** on short-slot turns (`lang`, `role`, `blood_group`, `units`, `consents`, `age`, `gender`, `weight`, `platelets`, `health`, `radius`, `offer`, `eligibility`) vs `speechTimeout="auto"` on open hospital/name/city turns — eliminating awkward multi-second silence pauses.

### 9.2 Fast NLU, Active Listening & Self-Correction (`ai-parser.js` & `ai-voice-brain.js`)
- **Sub-Second JSON Engine (`extractJsonWithAI`):** Calls **`gemini-3.5-flash-lite`** (~`711 ms` native JSON, `3.8s` timeout, **no `thinkingConfig`**) with **`gemini-flash-lite-latest`** (`4.2s`) and **`OPENROUTER_API_KEY`** (`OPENROUTER_MODEL`, `reasoning: { enabled: false }`, `4.5s`) fallbacks.
- **Deterministic Fast-Path (`hasQuickAnswer`):** Clean 1–3 word replies (e.g., `"O positive"`, `"yes"`, `"male"`, `"2 units"`) are parsed locally in `< 1 ms` without waiting on an LLM round-trip unless a question/concern/correction is detected.
- **Active Question Answering (`isQuestionOrConditional` + `direct_answer` + `mergeAnswerAndNextPrompt`):**
  - `isQuestionOrConditional` detects English, Telugu (`ఎక్కడ`, `ఎంత`, `ఎందుకు` + Romanized `ekkada`, `entha`, `cheppandi`, `dabbula`), and Hindi (`कहाँ`, `क्या`, `कैसे`, `कितना` + Romanized `kahan`, `kitna`, `batao`, `paise`) questions, uncertainties (`"not sure"`, `"maybe"`, `"wait"`), and corrections (`"sorry"`, `"change"`, `"actually"`).
  - `converseVoiceTurn` passes the last **6 turns (`slots.history`)** and instructs Priya to put a concise 1-sentence answer (`<= 18` words) into **`direct_answer`** and keep overall responses under **`22` words**.
  - After extracting any spoken slots and advancing `state`, `mergeAnswerAndNextPrompt(aiRes?.directAnswer, nextMissingSlotPrompt)` answers the caller's exact question **and asks only the true next missing step** — eliminating repeated/stale prompts!
- **Slot Corrections (`ai.correction === true`):** Callers can say *"Sorry, change blood group to A negative"* or *"Wait, change city to Vijayawada"* mid-call and overwrite the previously filled slot seamlessly.
- **Gender-Safe & Cooldown-Free:** Males are never asked pregnancy/breastfeeding questions, and callers asking *"I donated recently, can I still donate?"* are immediately assured there is no 3-month ban.

### 9.3 Inbound Call Journey (`POST /api/voice-inbound`)
1. **Call Answered:** Asks preferred spoken language (**English, Hindi, or Telugu**).
2. **`awaiting_language`:** Detects `en` / `hi` / `te`; if the caller already gave role and slots (e.g. *"Telugu — Apollo Vizag lo O positive 2 units urgent"*), skips answered steps and asks only what's missing. Saves session & call telemetry in parallel (`Promise.all`).
3. **`need_blood` Flow (`req_blood_group` → `req_units` → `req_location` → `req_patient_name`):** Resolves location via `resolveLocation`, creates `requests` row (`origin: 'voice'`), fires `dispatchEmergency` + `formatLiveBanksReply` in parallel, sends a **WhatsApp Live Tracking Link + `Stop Searching` button** to the caller's phone, reads localized confirmation, and hangs up.
4. **`become_donor` Flow (`donor_consents` → `resolveNextVoiceDonorState`):** Guides through consents → name → age → gender → weight → blood group → platelets → gender-aware 1-turn health check → city/area/pincode → travel radius (`3..100 km`). Uses `finishVoiceDonorRegistration` whenever all slots complete, sends the **Digital Donor Card + `/#/donor?donorId=...`** via WhatsApp, speaks congratulations, and hangs up.

### 9.4 Outbound Donor Alert Call (`POST /api/voice-donor-outbound`)
1. **Concurrency Guards:** If donor already responded via WhatsApp/App OR parent request already reached `enough_donors` / closed, thanks donor in their language and hangs up immediately.
2. **Steps `lang` → `offer` → `eligibility`:** Presents patient hospital, distance (`km`), units, and blood group; answers caller questions live; runs 1-turn active-health check (no fever/cold or 24h alcohol; zero 90-day ban); upon fit confirmation invokes `confirmContactByChannel(..., 'accepted', 'voice')`, reads spaced 6-digit OTP Donor Pass, pushes hospital + requester phone to donor's WhatsApp, and notifies requester.
3. **Call Status Telemetry (`event=status`):** Records duration (`estimated_cost_inr` at `ceil(duration/60) * 1.8`) in `voice_calls` and logs `busy`/`no-answer`/`failed`/`canceled` to `request_contacts.channel_status_call`.

---

## 10. Dual-Channel Dispatch, Cross-Channel Sync & Self-Request Guard

Implemented in `api/donor-dispatch.js` and enforced in `supabase/migrations/0024_self_request_guard.sql`:

1. **Geospatial Dispatch (`dispatchEmergency`):** Fetches active request, runs `find_nearby_eligible_donors` at `current_ring_km` (default `30.0 km`), inserts up to `WAVE_FANOUT_LIMIT = 5` eligible contacts into `request_contacts` with 6-digit `donation_code`, and dispatches **Meta WhatsApp Interactive Alert + Twilio AI Call** simultaneously via `Promise.allSettled` (with `warmTts` pre-warming Turn-0 audio).
2. **Self-Request Guard (`isSelfDonorForRequest`):**
   - Compares normalized trailing 10 digits (`last10`) of `requester_phone` against **both** `donor.phone` and `donor.whatsapp_number`, plus matches `requester_id === donor.user_id`.
   - Enforced across **4 layers**: SQL (`0024_self_request_guard.sql`), Dispatch API (`api/donor-dispatch.js` pre-insert + prune + `notifySingleDonor` + `confirmContactByChannel` + `handleDonorResponse`), Flutter Donor Alerts (`DonorAlertService`), and Flutter Live Tracking (`RequestSearchService`).
3. **Cross-Channel Anti-Confusion Sync (`confirmContactByChannel`):**
   - **Accept on WhatsApp first:** Immediately executes `cancelOrEndCall(call_sid)` to stop the donor's phone from ringing, prompts safety check if needed, issues OTP Pass + Requester contact, and updates requester.
   - **Confirm/Decline on Voice Call first:** Updates `request_contacts` (`confirmed_channel = 'voice'`), sends matching WhatsApp summary/OTP pass so donor knows not to tap the stale message, and alerts requester.
   - **Target Reached (`acceptedCount >= 3`):** Promotes request to `'enough_donors'`, cancels all remaining ringing outbound calls (`cancelRingingCallsForRequest`), and sends WhatsApp `[Keep Stopped] [Search More]` options to the requester.
4. **Supported `POST /api/donor-dispatch` Actions:** `dispatch`, `widen`, `stop`, and `sync_accept`.

---

## 11. Pan-India Geolocation & OpenStreetMap Blood Bank Discovery

Implemented across `api/_lib/geo.js`, `api/emergency-concierge.js`, and `lib/features/requester/services/location_service.dart` + `blood_bank_service.dart`:
- **Honest Resolution (`resolveLocation`):** Unrecognized addresses return `{ resolved: false }` instead of snapping to any pilot city.
- **3-Tier Coordinate Resolution:**
  1. Device / WhatsApp GPS Pin → OSM Nominatim `/reverse`
  2. 6-Digit Indian Pincode (`\b[1-9][0-9]{5}\b`) → Supabase `pincode_lookup` RPC → OSM Nominatim postal fallback
  3. Free-Text Place / Hospital → OSM Nominatim `countrycodes=in`
- **Pan-India Blood Bank Discovery (`fetchNearestBanks` & `BloodBankService.getNearestBanks`):** Queries Supabase verified stock RPCs first (`find_nearby_banks_with_stock` / `nearest_banks`), then automatically queries live **OpenStreetMap Overpass API** (`amenity=blood_bank`, `healthcare=blood_bank`, `healthcare:speciality~blood` via `overpass-api.de`, `overpass.kumi.systems` mirror, and Nominatim bounded fallback) whenever no verified partner bank sits within **`25 km`** (strict `100 km` ceiling). Web builds route OSM requests via `/api/emergency-concierge` (`action=geocode` / `action=nearby_banks`) when browser CORS blocks direct calls.

---

## 12. Supabase Schema, Key RPCs, Governance & DPDP Compliance (`0001`–`0024`)

Built across **24 sequential SQL migrations** (`0001_init.sql` through `0024_self_request_guard.sql`):

- **Directory & Stock:** `blood_banks`, `bank_stock`, `bank_stock_history`, `hospitals`, `pincodes`, `partners`.
- **Donors & Drives:** `donors`, `donor_private`, `donor_location`, `donor_health`, `donor_prefs`, `consents`, `donor_badges`, `bank_camps`, `camp_signups`.
- **Emergency Lifecycle:** `requests`, `request_contacts`, `request_donor_cards`, `donations`, `request_access_keys`.
- **Omnichannel & Governance:** `inbound_sessions`, `voice_calls` *(metadata/duration/cost only — zero audio or call transcript storage)*, `message_events`, `webhook_events`, `notifications`, `app_settings`, `admin_roles`, `admin_permissions`, `admin_role_permissions`, `admin_user_roles`, `approval_requests`, `admin_step_up_tokens`, `maintenance_windows`, `data_exports`, `cost_rate_cards`, `cost_events`, `usage_events` & `audit_logs` *(immutable DB triggers)*, `requester_profiles`, `prescription_reviews`, `needs_human_cases`, `safety_incidents`, `dpdp_requests`, `regional_broadcasts`, `suppression_list` *(SHA-256 phone hashes)*.
- **Key Security-Definer RPCs:** `find_nearby_eligible_donors`, `dispatch_request_to_donors` (`0024_self_request_guard.sql`), `nearest_banks`, `pincode_lookup`, `bank_set_stock`, `bank_confirm_donation`, `bank_reject_donation`, `bank_expected_donors`, `bank_create_camp`, `bank_check_in_camp_attendee`, `preview_broadcast_audience`, `dispatch_geo_broadcast`, `submit_approval_request`, `decide_approval_request`, `create_data_export`, `check_phone_suppressed`, `purge_expired_ephemeral_data`, `claim_requests_for_tick`, `expire_old_requests`, `ai_voice_seconds_today`.

---

## 13. Environment Configuration, Deployment & Dashboard Webhooks

### 13.1 Required Environment Variables (`.env` / Vercel Server Env)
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
# Optional: set TWILIO_VOICE_MODE=say to bypass Gemini WAV and use Twilio <Say>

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
GEMINI_API_KEY=<gemini-key>
OPENROUTER_API_KEY=<openrouter-key>
OPENROUTER_MODEL=nvidia/nemotron-3.5-lightning:free
EMERGENCY_HELPLINE_PHONE=+919849497911
APP_ENVIRONMENT=production
DEBUG_MODE=false
```

### 13.2 Twilio Console Dashboard Configuration
For `+15703881774` in **Twilio Console → Phone Numbers → Manage → Active numbers**:
1. **Configure with:** Webhook, TwiML Bin, Function, Studio Flow, Proxy Service
2. **A call comes in:** **Webhook** → `https://bloodnorms.vercel.app/api/voice-inbound` (**HTTP `POST`**)
3. **Call status changes:** `https://bloodnorms.vercel.app/api/voice-inbound?event=status` (**HTTP `POST`**)
   > *(Note: Outbound donor alert calls set their `Url` and `StatusCallback` dynamically per-call via REST API to `/api/voice-donor-outbound`, so the Active Number only needs `/api/voice-inbound` configured in Twilio Console.)*
4. **Voice Geo-Permissions:** Enable **India (`+91`)** under **Voice → Settings → Geo Permissions**.
5. **Trial Account Test Numbers:** While on Twilio Trial, add donor/requester test numbers under **Phone Numbers → Manage → Verified Caller IDs** (or upgrade out of Trial to call any unverified Indian mobile freely).

### 13.3 Meta WhatsApp Dashboard Configuration
In **Meta App Dashboard → WhatsApp → Configuration → Webhook**:
- **Callback URL:** `https://bloodnorms.vercel.app/api/webhook`
- **Verify Token:** `bloodnorms_wa_verify`
- **Subscribed Fields:** `messages`

### 13.4 Database Migration & Deployment Checklist (User-Executed)
1. **Apply Pending SQL Migration in Supabase SQL Editor:** Execute [`0024_self_request_guard.sql`](supabase/migrations/0024_self_request_guard.sql) so DB RPC `dispatch_request_to_donors` matches API/Flutter self-request exclusion.
2. **Build & Deploy to Vercel (when ready):**
   ```powershell
   cd c:\BloodNorms
   flutter pub get
   flutter analyze --no-fatal-infos
   flutter build web -o public
   $env:NODE_OPTIONS="--dns-result-order=ipv4first"
   vercel --prod --yes
   ```
   > `.vercelignore` excludes `build/`, `.dart_tool/`, native folders, and docs so Vercel uploads `public/` cleanly alongside all 7 serverless routes under `api/`.

---

## 14. Repository Structure & Verification Commands

### Repository Layout
```text
BloodNorms/
├── api/                         # Vercel Serverless Endpoints (Node.js)
│   ├── webhook.js               # Meta WhatsApp webhook
│   ├── ai-responder.js          # Unified WhatsApp role menu & intake concierge
│   ├── voice-inbound.js         # Twilio inbound multilingual human AI + /?tts=1 WAV endpoint
│   ├── voice-donor-outbound.js  # Twilio outbound donor alert AI call handler
│   ├── donor-dispatch.js        # Dual-channel dispatcher, warmTts, cross-sync & self-guard
│   ├── emergency-concierge.js   # Request creation & Pan-India bank reply / OSM proxy
│   ├── whatsapp-sender.js       # Meta Cloud API sender + template fallback
│   └── _lib/                    # ai-voice-brain.js, ai-parser.js, donor-registration.js,
│                                # geo.js, phone.js, supabase.js, twilio.js
├── lib/                         # Flutter Application (Requester, Donor, Bank, Admin)
├── public/                      # Compiled Flutter Web output served by Vercel
├── supabase/
│   ├── 00_master_schema.sql
│   └── migrations/              # 24 SQL migrations (0001..0024)
├── vercel.json                  # SPA fallback rewrite + /api bypass
└── .github/workflows/ci.yml     # Flutter lint + Node API syntax + SQL migration check
```

### Local Verification Commands
```powershell
# Flutter static analysis
flutter analyze --no-fatal-infos --no-fatal-warnings

# Node.js syntax check on all serverless API files
Get-ChildItem -Path api -Recurse -Filter *.js | ForEach-Object { node -c $_.FullName }
```

---

> *BloodNorms Emergency Blood Network · Production Helpline: **+91 98494 97911** · WhatsApp: **+91 90524 93747** · Voice AI: **+1 570 388 1774***
