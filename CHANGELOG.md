# Changelog

## Native cases/parser/SSO alignment — 2026-12-02

- Replace grouped native case List with independent compact stage-colored cards matching the mock.
- Rebuild detail with form/receipt header, combined phase card, decoded timeline, semantic flags, notices/appointments, timezone and JSON/source controls.
- Adapt 64 upstream event meanings plus SA with MIT attribution; prioritize created timestamps and keep unknown fields/flags intact.
- Detect actual silent timestamp changes across snapshots, preserve pin preference and distinguish intent-to-deny from denial.
- Automatically follow successful sign-in into My USCIS, wait for cases, sync and dismiss; retain interactive MFA/challenge handling and cancellation isolation.
- Add portal-routing and offline adapter regression checks; device sign-in/layout still require validation.

## Native live-data / login correction — 2026-12-02

- Remove bundled native bulletin JSON and retired UI source; enforce fixture-free native resources before/after builds.
- Load only versioned network/official caches; ignore legacy unmarked bulletin/account/case caches.
- Save accounts only after successful authenticated case sync; open sign-in/verification automatically on auth failure through one sheet coordinator.
- Add approved GitHub live-data fallback when R2 is unavailable, shared by all public-data screens and labeled with its actual source.
- Require explicit publisher input and add a real-upstream download/validation command; preserve Xcode signing settings during project generation.

## Native UI repair — 2026-12-02

- Align native layouts with the approved compact mock, distinct system cards, single glass actions, one-line filters, padded movement badges and a year-aware ascending history axis.
- Preserve the selected bulletin filters when opening category history; use friendly category labels.
- Start official sign-in at `https://myaccount.uscis.gov/sign-in`.
- Add cookie-free R2 manifest/shard sync, hash/schema validation, incremental month reuse, protected offline cache and source status.
- Add deterministic public snapshot export and a manual Wrangler publisher that verifies shards before updating the manifest.
- Keep cloud upload, daily scheduler and device UI validation explicitly pending.

## Native iOS checkpoint

- Add initial SwiftUI/Xcode project, split feature views, domain models, protected case storage and per-account WebKit sessions.
- Centralize Safari-compatible User-Agent configuration; same-origin API reads share WebKit session identity.
- Add 15 executable domain checks and deterministic build/project scripts.
- Track incomplete features and sandbox-blocked full build explicitly in docs/IOS-IMPLEMENTATION.md.

## 0.4.0 — 2026-12-02

- Replace square boolean checkboxes with shared native-style switches and switch semantics.
- Package a local subset of 30 Font Awesome Free icons with attribution.
- Align detail progress endpoints and notice title/subtitle edges.
- Give movement badges consistent vertical/horizontal padding at every viewport size.
- Centralize circular glass navigation actions, including sheet close and welcome language controls.
- Move editable mock/spec sources under design/, split screens and shared UI/transport adapters, generate dist/.
- Document native module boundaries, direct R2/CDN reads, the small publisher service, bucket/domain/cache setup and environment samples.
- Add persistent project instructions for Codebase Memory-first work.
- Update the current specification to 55 acceptance criteria.

## 0.3.0 — 2026-12-02

- Display full fictional receipt numbers by default; add a persistent partial-hide setting.
- Add long-press / context copy menus that copy the full receipt number.
- Use My cases, Priority date, Visa Bulletin and History navigation labels.
- Lead details with form type and receipt subtitle.
- Add colored event types, event codes, silent-update distinctions and status flags.
- Put A/B first and group / month / country dropdowns together on both visa pages.
- Highlight advance / retrogression days while preserving plain Unchanged text.
- Synchronize the specification and 48 acceptance criteria.

## 0.2.0 — 2026-12-02

- Split Bulletin and History into separate main tabs.
- Fit priority-date data and the current 10-category bulletin table above the tab bar.
- Added English / Chinese / System language preferences.
- Added first-launch visa category and birthplace setup with shared defaults.
- Simplified cases to form, receipt, applicant and one-line status; moved account selection to Settings.
- Removed date header, summary cards, tracking section and toolbar refresh buttons.
- Added signed-out cases with USCIS sign-in and a bulletin shortcut.
- Added stage-specific icons and amber RFE attention treatment.
- Changed detail title to receipt number and combined status with stage progress.
- Updated spec and acceptance criteria to 40 cases.

## 0.1.0 — 2026-12-02

- Confirmed three tabs, multi-account support and no notifications in v1.
- Selected armanckeser/visa-bulletin-data; pre-2015-10 backfill deferred.
- Added iOS-inspired interactive cases, detail, account and simulated login flows.
- Added personal priority-date settings and missing USCIS chart-rule states.
- Added bulletin overview and 135-month historical snapshot with step charts.
- Added WidgetKit mode / family preview and countdown configuration.
- Added product / technical review draft, acceptance matrix and integration questions.
- Preserved raw source category identifiers and calendar-date semantics.
