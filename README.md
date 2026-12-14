# USCIS Status Checker

Version 0.4.0 — native iOS-first / Android-later app **native implementation and design workspace**. The initial native iOS implementation is now under apps/ios; see docs/IOS-IMPLEMENTATION.md for current coverage and validation limits. The web mock uses fictional cases and sign-in; it does not contact USCIS or upload data.

[Interactive mock](https://uscis-tracker-design.thristram.chatgpt.site/) · [Published spec](https://uscis-tracker-design.thristram.chatgpt.site/spec.html)

## Run the design preview

Requires Node.js 22+, npm and Python 3:

```sh
npm ci --ignore-scripts
npm run build
npm run check
npm run preview
```

Open http://127.0.0.1:8765/ and /spec.html. `dist/` is generated; edit the sources below.

## Project map

| Location | Purpose |
| --- | --- |
| `design/mock/` | Interactive UI source, shared components, local icons and data fixture |
| `design/spec/USCIS-Tracker-Spec-v0.4.md` | Current product/technical review draft, 55 acceptance criteria |
| `design/spec/archive/` | Previous review versions |
| `apps/ios/`, `apps/android/` | Native implementation boundaries, iOS source / Android planned |
| `services/bulletin/` | Proposed sync / contribution service boundary |
| `packages/contracts/` | Cross-platform data contract boundary |
| `infra/r2/` | Sample public read CORS configuration |
| `scripts/` | Reproducible build, icon subsetting, spec rendering and checks |
| `.env.example` | Future environment contract, placeholders only |

## Read before implementation

- [Setup guide](docs/SETUP.md)
- [Architecture and module ownership](docs/ARCHITECTURE.md)
- [R2 bucket, domain, CDN and cost instructions](docs/R2-SETUP.md)
- [CDN architecture decision](docs/adr/0001-public-bulletin-cdn.md)
- [Working instructions](AGENTS.md)

Use system-native switches in production (SwiftUI Toggle / Material 3 Switch). The web mock approximates those controls and iOS Liquid Glass. It uses a local Font Awesome Free 7.3.1 SVG subset; attribution and license are in `third-party/`.

Native bulletin reads use R2 first, then the approved live GitHub upstream when R2 is unavailable. Native builds contain no sample bulletin/case data; offline data must come from a prior successful network fetch. See [network data and confirmed accounts](docs/LIVE-DATA-AND-LOGIN.md). See [native UI repair and cloud handoff](docs/UI-REPAIR-AND-CLOUD.md). A manual publisher validates and uploads public data; scheduled sync and contribution ingestion remain future service work. No Vercel app-data proxy. The initial 135-month R2 import is now published and verified, including historical USCIS chart choices and date provenance. No daily scheduler is deployed. See [one-time history import](docs/BULLETIN-HISTORY-IMPORT.md).

Source data: armanckeser/visa-bulletin-data, dated snapshot 2026-12-02, 135 months (2015-10 through 2026-12). The snapshot is not independently verified in every cell; missing USCIS filing-chart rules remain missing. Pre-2015 backfill is deferred.

Subsequent tasks must locate relevant symbols/dependencies through Codebase Memory first, check coverage and verify the necessary source before edits. Index name `uscis-status-checker`; re-index the actual checkout path after relocation. Keep UI, spec, acceptance matrix and CHANGELOG synchronized. Keep secrets and personal case data out of this repository.

Native case parsing/UI and automatic login handoff: [CASE-PARSING-AND-UI.md](docs/CASE-PARSING-AND-UI.md). Event-code attribution is preserved under `third-party/uscis-tracker/`.
