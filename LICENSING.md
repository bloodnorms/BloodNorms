# ⚖️ BloodNorms Multi-Layer Open-Source Licensing Matrix

To provide clear legal protection for **hospital partners, health-tech adopters, government blood banks, individual contributors, and downstream self-hosters**, **BloodNorms** applies a **multi-layer SPDX licensing architecture** rather than a single bare file. Every artifact category in the repository is covered cleanly below.

---

## 1. Layer-by-Layer License Summary

| Repository Scope / Asset Type | SPDX Identifier | Canonical Reference & Notes |
|---|---|---|
| **Application & Backend Source Code** (`lib/`, `api/`, `vercel.json`, `.github/`, build configs) | **`MIT OR Apache-2.0`** | Dual-licensed. Adopters may elect the [**MIT License**](LICENSE) (simplicity & GPLv2/v3 compatibility) **or** the [**Apache License 2.0**](https://www.apache.org/licenses/LICENSE-2.0) (express patent grant, patent retaliation termination, contribution grant, and explicit trademark reservation). Downstream redistributors selecting Apache-2.0 must preserve [`NOTICE`](NOTICE). |
| **Database Schema & RPC Migrations** (`supabase/00_master_schema.sql`, `supabase/migrations/0001..0024`) | **`MIT OR Apache-2.0`** | Open-source PostgreSQL / PostGIS DDL, triggers, RLS policies, and RPC definitions. (Runtime extension dependencies noted in [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md).) |
| **Documentation, Architecture Specs & AI Voice/WhatsApp Prompt Copy** (`README.md`, `*.md`, conversational `en`/`hi`/`te` prompts) | **`CC-BY-4.0`** | Licensed under [**Creative Commons Attribution 4.0 International**](https://creativecommons.org/licenses/by/4.0/) unless otherwise noted. Free to share and adapt with proper attribution to BloodNorms Contributors and visible indication of changes. |
| **Map Tiles & Discovered Blood Bank Listings** (OpenStreetMap, Nominatim, Overpass outputs) | **`ODbL-1.0`** | Live geospatial & directory data sourced from [**OpenStreetMap**](https://www.openstreetmap.org/copyright) contributors under the **Open Database License 1.0**. Any derived public OpenStreetMap datasets remain subject to ODbL share-alike & attribution terms. |
| **Contributor Provenance & Sign-Off** (All PRs & commits) | **`DCO-1.1`** | Governed by the **Developer Certificate of Origin (`DCO.md`)** confirming every submitter legally holds rights to contribute their work under BloodNorms' project licenses. |
| **Brand Names, `EMGNCY` App Logo, Marks & Live Helplines** | **Reserved Rights** | Governed by [`TRADEMARKS.md`](TRADEMARKS.md) and [`NOTICE`](NOTICE) (explicitly reserved under Apache-2.0 Section 6 principles; **`EMGNCY.png`** is scoped to in-app UI & launcher/favicon branding only). |

---

## 2. How Dual Licensing (`MIT OR Apache-2.0`) Protects Users & Contributors

Releasing all BloodNorms software code under **`MIT OR Apache-2.0`** combines two complementary strengths:
1. **Patent & Enterprise Assurance (`Apache-2.0`):** Every contributor grants an explicit royalty-free patent license to users for the code they submit, with automatic patent-litigation termination if a claimant sues adopters over contributor patents, alongside clear **No Warranty / Limitation of Liability** protection for volunteer open-source authors.
2. **Ecosystem & Permissive Reach (`MIT`):** Hospital IT teams, civic hackathons, NGOs, and downstream open-source stacks (including Flutter, Node.js, and GPL-compatible toolchains) can integrate BloodNorms with minimal friction while retaining copyright & license notices.
3. **Humanitarian Brand Protection ([`TRADEMARKS.md`](TRADEMARKS.md) & [`NOTICE`](NOTICE)):** Neither license grants permission to impersonate official BloodNorms infrastructure, misuse live emergency numbers (`+91 98494 97911`, `+91 90524 93747`, `+1 570 388 1774`), or market paid/commercial blood brokerage under the BloodNorms name.

---

## 3. Clinical & Legal Safety Disclaimer

BloodNorms is **open-source emergency coordination and logistics software** — **not** a licensed blood bank, medical device, clinical laboratory, or telemedicine diagnostic provider:
- All clinical screening (hemoglobin, infectious-disease serology, blood cross-matching, donor deferral, apheresis eligibility) **must** be conducted solely by a qualified **attending Medical Officer** at a licensed blood centre following **NBTC (National Blood Transfusion Council)** and **CDSCO / Drugs & Cosmetics Rules** guidelines.
- Deployers self-hosting forks are independently responsible for local hosting, regulatory compliance (**DPDP Act 2023**, telecom DLT/Meta/Twilio registration), credential security, and medical oversight.

---

> *For full third-party package attributions see [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md). For contributor certification see [`DCO.md`](DCO.md).*
