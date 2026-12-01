# 🏛️ Project Governance

**BloodNorms** is operated as an open-source, community-maintained humanitarian project under the [MIT License](LICENSE).

---

## 1. Guiding Principles

1. **Patient & Donor Safety First:** Architectural elegance never overrides clinical eligibility clarity, privacy under India's **DPDP Act 2023**, or reliable failover when networks degrade.
2. **100% Free & Non-Commercial Core:** The upstream repository will never introduce paywalls, paid blood brokerage, donor ranking auctions, or monetization of emergency blood requests.
3. **Pan-India Neutrality & Open Data:** All geolocation and emergency discovery flows rely on open standards (OpenStreetMap Nominatim & Overpass API) alongside opted-in verified partner blood banks, without hardcoded city restrictions.
4. **Transparency & Immutable Accountability:** Governance actions, bulk broadcasts, data exports, and killswitches adhere to dual-control **Four-Eyes** verification and immutable audit trails.

---

## 2. Community Roles

| Role | Responsibilities & Permissions |
|---|---|
| **Contributors** | Anyone opening issues, improving docs/translations (`EN`, `HI`, `TE`, new regional languages), reporting bugs cleanly, or submitting PRs complying with [CONTRIBUTING.md](CONTRIBUTING.md) and [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md). |
| **Domain Reviewers** | Trusted contributors advising on Flutter accessibility, Twilio/Gemini Voice AI UX, clinical blood bank operations (`BR-01..BR-24`), or PostgreSQL PostGIS performance/RLS. |
| **Maintainers** | Steward `main`, review PRs after CI gates (`flutter-quality-gate`, `serverless-api-gate`, `database-lint`), coordinate releases & SQL migrations, enforce [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md), and triage private advisories in [SECURITY.md](SECURITY.md). |

---

## 3. Decision-Making & Change Process

- **Standard Changes (Bug fixes, docs, localization, UI refinements):** Submitted via Pull Request targeting `main`. Requires passing CI checks and review by at least one maintainer.
- **Architectural / Schema Changes (New SQL migrations, Voice/WhatsApp state machine modifications, dispatch/cooldown/privacy rules):**
  1. Open a [Feature / Proposal Issue](.github/ISSUE_TEMPLATE/feature_request.yml) summarizing clinical rationale, DPDP impact, and fallback behavior.
  2. Gather consensus from maintainers on backward compatibility across Web, WhatsApp, Voice AI, and Supabase RPCs.
  3. Ship additive, idempotent migrations (`00NN_<slug>.sql`) plus documentation updates in `README.md` and `AGENTS.md`.
- **Stepping Up to Maintainership:** Sustained, high-quality contributions across PR reviews, localization, testing, or security hardening may be invited to join `@bloodnorms/maintainers` by rough consensus of active maintainers.
