# 📜 Third-Party Open-Source Licenses & Open-Data Attributions

**BloodNorms** stands on the shoulders of the open-source and open-data ecosystem. Every direct dependency listed in [`pubspec.yaml`](pubspec.yaml), runtime database/mapping platform, and third-party API is documented below alongside its verified upstream license.

---

## 1. Flutter & Dart Direct Dependencies (`pubspec.yaml` & Pub Cache Verified)

| Package | Resolved Version Verified | Upstream License (SPDX) | Copyright / Maintainer Notice | Role in BloodNorms |
|---|---|---|---|---|
| `flutter` / `flutter_localizations` | SDK (`3.44.1`) | `BSD-3-Clause` | The Flutter Authors | Cross-platform Web & Mobile UI + EN/HI/TE localization |
| `cupertino_icons` | `1.0.9` | `MIT` | Copyright (c) 2016 Vladimir Kharlampidi | Apple iconography fallback tokens |
| `supabase_flutter` | `2.18.3` | `MIT` | Copyright (c) 2020 Supabase | PostgREST, Realtime WebSockets, Auth, Storage & RPC client |
| `go_router` | `14.8.1` | `BSD-3-Clause` | Copyright 2013 The Flutter Authors | Declarative routing (`/live/:id`, `/b`, `/donor`, `/bank`, `/admin`) |
| `flutter_riverpod` | `2.6.1` | `MIT` | Copyright (c) 2020 Remi Rousselet | Reactive application state & providers |
| `flutter_map` | `7.0.2` | `BSD-3-Clause` | Copyright (c) 2018-2024 the `flutter_map` authors | Interactive OpenStreetMap hospital & donor radar map |
| `latlong2` | `0.9.1` | `Apache-2.0` | Copyright 2015 Michael Mitterer | Geospatial lat/lng coordinate types & distance calculations |
| `url_launcher` | `6.3.3` | `BSD-3-Clause` | Copyright 2013 The Flutter Authors | Launches `tel:`, `wa.me/`, and Google Maps navigation links |
| `intl` | `0.20.2` | `BSD-3-Clause` | Copyright 2013 the Dart project authors | Locale formatting & i18n message support |
| `shared_preferences` | `2.5.6` | `BSD-3-Clause` | Copyright 2013 The Flutter Authors | Persists local `active_request_id` and `current_donor_id` session state |
| `crypto` | `3.0.8` | `BSD-3-Clause` | Copyright 2015 the Dart project authors | Cryptographic hashing utilities |
| `geolocator` | `13.0.4` | `MIT` | Copyright (c) 2018 Baseflow | Device GPS location detection |
| `http` | `1.6.0` | `BSD-3-Clause` | Copyright 2014 the Dart project authors | OSM Nominatim/Overpass and Vercel `/api` HTTP client calls |
| `flutter_dotenv` | `5.2.1` | `MIT` | Copyright (c) 2018 java-james | Optional opt-in local env loading (`USE_DOTENV=true`) |
| `flutter_lints` *(dev)* | `6.0.0` | `BSD-3-Clause` | Copyright 2013 The Flutter Authors | Dart static lint rules (`analysis_options.yaml`) |

---

## 2. Backend Runtime, Database & Mapping Platforms

| Component | License / Legal Framework | Usage in BloodNorms |
|---|---|---|
| **Node.js `22.x` (`api/`)** | `MIT` | Native CommonJS serverless endpoints using built-in `fetch`, `crypto`, and `URLSearchParams` (zero external `npm` runtime dependencies in `api/`). |
| **PostgreSQL (`16`)** | `PostgreSQL License` | Relational persistence, row-level security, audit immutability triggers, and transactional RPCs. |
| **PostGIS Extension** | `GPL-2.0-or-later` | External spatial database extension accessed purely via SQL queries/functions (`geography`, `st_dwithin`, `st_distance`). |
| **OpenStreetMap, Nominatim & Overpass API** | `ODbL-1.0` | Public map tiles (`tile.openstreetmap.org`), Pan-India geocoding, and live external blood bank discovery (`overpass-api.de`, `overpass.kumi.systems`). |

---

## 3. Proprietary External Service Integrations (BYO Credentials)

Self-hosters configure their own API accounts and accept each provider's respective Terms of Service via `.env` (see [`.env.example`](.env.example)):
- **Supabase Cloud / Self-Hosted Platform** (`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`)
- **Twilio Programmable Voice & REST Calls API** (`TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`)
- **Meta WhatsApp Cloud API (`v19.0`)** (`WHATSAPP_PHONE_NUMBER_ID`, `WHATSAPP_ACCESS_TOKEN`)
- **Google Gemini API (`gemini-3.5-flash-lite`, `gemini-flash-lite-latest`, `gemini-3.8-flash-lite-tts`, `gemini-2.5-flash-preview-tts`)** (`GEMINI_API_KEY`)
- **OpenRouter API (Fallback NLU)** (`OPENROUTER_API_KEY`)
- **Vercel Serverless Platform** (Hosts `public/` static web output & `/api/*.js` functions)

---

> *No proprietary, copyleft-viral client binary, or unattributed third-party asset is bundled into the Flutter Web or Mobile distribution.*
