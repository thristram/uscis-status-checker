# Case parsing, compact UI and automatic My USCIS handoff

This is the follow-up correction to the native My cases/detail screenshots. The approved compact mock remains the layout reference; its fictional cases are not application resources.

## Parser and data source

`Domain/USCISCodebook.swift` adapts all 64 dictionary entries plus the form-specific SA approval path from https://github.com/uscis-tracker/uscis-tracker.github.io/blob/main/js/main.js . The exact source hash and MIT attribution are recorded in `third-party/uscis-tracker/`; the license is also available inside the native interpretation sheet.

`CasePresentation` centralizes headline selection, form-specific EAD/travel/green-card labels, phase, icon/tone, flags, notices, UTC filing date and timeline. It parses the actual USCIS envelope or an unwrapped data object. It does not require a nonexistent `statusTitle` field. A headline captured from an explicit status node in the same receipt's official portal card takes precedence; otherwise the UI interprets the API's current action/events using the dictionary. Raw JSON remains untouched.

- Events sort by `createdAtTimestamp`, falling back to `createdAt`, `eventTimestamp`, then `eventDateTime`. Separate same-code events remain separate. Original event dates/IDs are available in each event's disclosure.
- H008/SA and the approval/card families are recognized even when `closed` or group flags lag. Final EA/IFA denial is separate from an intent to deny. A later RFE response clears a historical RFE warning; outstanding RFE/action flags use amber attention.
- Filing is a fixed UTC calendar date. Event dates use the selected timezone; the source timestamp field remains visible. Submission and record-update rows are identified as derived/app rows, never inserted into API JSON.
- A moved case timestamp with unchanged event records across two successful snapshots creates an observed silent-update entry. A single snapshot whose updated time exceeds its events is only labeled a record update. Neither is proof of officer review.
- Missing flags stay unknown. The app does not infer interview waiver from missing interview events, or predict imminent approval from FTA1/acknowledgment. Those are deliberate limits on some of the upstream narrative inferences.

## Native layout

My cases now uses separate compact cards rather than one grouped List section. Each card has a stage-specific colored icon, form/receipt identity and a second row with applicant plus one-line headline. Pin/unpin matches the mock and survives case refresh.

Detail uses form title and copyable receipt subtitle, one combined phase/status/progress card, a timeline immediately afterward, application metadata, colored semantic flags, notices including appointment date/letter ID, optional evidence/document records and original JSON export. Notice titles/subtitles share an alignment edge. The progress track's endpoints align with the card separator. Technical interpretation/attribution is behind one source control; repeated placeholder warnings are removed from event rows.

## Automatic handoff

The official WebView retains the account's persistent data store and central Safari-compatible UA. The app observes routing state without reading password or OTP values:

1. Wait for the user to complete sign-in/MFA/website challenge.
2. Follow the observed official My USCIS/SSO link, preserving the site's click handler (POST/CSRF) in the same WebView, or enter the canonical My USCIS origin after a signed-in dashboard is observed.
3. Wait for the rendered case list and a stable receipt-number set.
4. Fetch JSON via the same-origin case service, using that WebView's credentials, then confirm/cache the account and dismiss sign-in automatically.

`PortalFlow` only routes within the two official HTTPS origins. External identity/challenge pages are left to the user. Each account has separate tasks/state; cancellation stops polling, stale tasks cannot overwrite a new flow, and a cancelled draft cannot save late network results. Generic server errors retain cached cases and allow Retry sync; they are not classified as expired login. The 50-case discovery limit and account-page pagination remain integration limits.

## Verification limits

The deterministic domain/portal-routing regression suite, offline DOM/API adapter checks, source resource guard and iOS SDK typechecks are run for this change. SwiftUI expressions are additionally checked with the SDK's classic State wrapper through a temporary alias and without Observation macro expansion. This is not a full app build or a simulator rendering result.

Full build and end-to-end USCIS login/MFA/SSO, changing portal markup, pagination, real-device layout and larger text must be exercised in the user's Xcode/device environment. The task sandbox still restricts Swift macro plugins/CoreSimulator. No real credentials or OTPs are used by the tests.

Commands from the project root:

```sh
sh scripts/check-ios.sh
node scripts/check-portal-scripts.mjs
sh scripts/check-bulletin-sync.sh
python3 scripts/check-native-data.py
sh scripts/build-ios.sh
```
