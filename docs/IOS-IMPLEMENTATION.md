# iOS implementation checkpoint

The user authorized native implementation after the v0.4 mock review. This checkpoint is source under development, not a release or a claim of end-to-end API compatibility.

## Implemented source

- Deterministic Xcode project generator; SwiftUI app targeting iOS 26+, four independent tabs.
- Shared system Toggle, circular Liquid Glass action and badge components; feature views in separate files. English/Chinese localization resources cover primary controls; remaining diagnostic strings need translation review.
- Profile onboarding and persisted category/country/PD defaults, receipt hiding/copy, confirmed multi-account storage and centralized automatic sign-in/verification sheets. Draft accounts are not saved.
- Bulletin/history use network data only: R2 manifest/shards first, approved live GitHub upstream fallback, source-labeled versioned cache; chart segments break at C/U/missing data. Priority-date logic uses strict cutoff comparison and preserves missing USCIS filing-chart rules.
- Typed domain envelope preserving unknown JSON, false/null/missing; protected device-side case cache and independent sync errors.
- Central cookie-free public HTTP transport. Separate OfficialSessionCoordinator owns one persistent WebKit data store per account UUID.
- Official website sign-in, automatic authenticated My USCIS handoff/receipt discovery, and same-origin case JSON read. Safari-compatible application UA suffix is configured centrally with the running device OS version. API fetch inherits WebKit's UA and session; no JS User-Agent header override or copied cookie jar. Challenges remain interactive on the official site.
- Source API path: https://github.com/uscis-tracker/uscis-tracker.github.io/blob/main/index.html . Receipt discovery currently reads rendered account text/links; pagination or changes in portal structure require device testing.

## Validation

- `sh scripts/check-ios.sh`: 15 executable domain checks passed (calendar validation, equality, C/U, leap dates, JSON roundtrip/flags, history coverage/gaps).
- All Swift files passed compiler syntax parsing.
- Models + OfficialSessionCoordinator passed iOS Simulator SDK typechecking.
- Full xcodebuild was attempted. The task sandbox blocks sandbox-exec used by Swift macro plugins (SwiftUIMacros/ObservationMacros), and CoreSimulatorService is unavailable. Thus a full build and simulator UI run have NOT passed. No security settings were weakened to work around this.

## Run outside the task sandbox

```sh
sh scripts/check-ios.sh
sh scripts/build-ios.sh
open apps/ios/USCISTracker.xcodeproj
```

Choose a signing team and unique bundle ID in Xcode before device deployment. Complete USCIS login yourself; do not send credentials to chat. Test two distinct account sessions, challenge/cancellation, expired cookies, case discovery completeness and JSON payloads. The app labels dictionary-derived headlines separately from captured official portal text.

## Still outstanding

- Resolve any remaining full-build type/UI errors in an unrestricted Xcode build; device UI/large text/dark mode checks.
- End-to-end USCIS login/API and automatic SSO validation, account-page pagination and real DOM status-selector coverage. Dictionary parsing, phase/progress UI, silent snapshot diff and notice/document metadata views are now implemented; see CASE-PARSING-AND-UI.md.
- Widget extension/App Group configuration, selectable widget modes and privacy configuration.
- Initial R2 snapshot publication, scheduled upstream publisher and contribution validation service. Manifest/shard repository, live refresh and manual export/publish scripts now exist; no remote upload has been performed here.
- History interaction refinements, full translation/accessibility review, cross-view profile change propagation and production cache migrations.
- Android implementation.

## Location and persistence

The requested `/Users/thristram/Developer/uscis-status-checker` is still not writable from this task. The primary project already exists at that path. This repair is prepared in an isolated allowed staging checkout and supplied as a hash-checked, backup-producing update installer; do not resume editing the retired original checkout. Re-index the primary project after applying the repair. This is separate from the Xcode macro-plugin restriction.

Latest repair details and validation commands: [UI-REPAIR-AND-CLOUD.md](UI-REPAIR-AND-CLOUD.md). The earlier user-run native baseline build passed; that does not validate this subsequent repair.

Current data/login correction and legacy cache handling: [LIVE-DATA-AND-LOGIN.md](LIVE-DATA-AND-LOGIN.md). Native target contains no bundled bulletin or fictional case data.

Latest native case implementation: [CASE-PARSING-AND-UI.md](CASE-PARSING-AND-UI.md).

Typography/navigation revision, implemented in the primary checkout: [UI-TYPOGRAPHY-NAVIGATION.md](UI-TYPOGRAPHY-NAVIGATION.md). This checkout is now writable; the older staging-only location note above is historical. The full-build macro restriction remains.

Xcode UI follow-up: the primary project built and ran on the connected iPhone 17 Pro Max and the iPhone 17 Pro simulator. Device Hub case-list and sign-in screenshots and an Xcode onboarding view-hierarchy capture were inspected; see UI-TYPOGRAPHY-NAVIGATION.md for exact coverage. The shell-only macro failure does not apply to Xcode’s normal build path.
