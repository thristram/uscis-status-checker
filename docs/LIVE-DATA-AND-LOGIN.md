# Native network data and confirmed accounts

**R2 status update:** the initial history import is now published and verified. Earlier 404/unseeded status below is historical; see [current import evidence](BULLETIN-HISTORY-IMPORT.md).
Follow-up to the UI repair, 2026-12-02 Pacific. This supersedes the earlier bundled-snapshot behavior described in UI-REPAIR-AND-CLOUD.md.

## What was happening

The old native app packaged `Resources/bulletins.json`, loaded it immediately, and tried R2 afterward. Visa Bulletin, History and Priority date all used that one snapshot when R2 failed. The public R2 manifest was checked again for this task and returned HTTP 404. There was no client-side official-website scraper and no daily R2 publisher deployed.

`addAccount()` used to save `USCIS 1` before opening sign-in. Cancelling sign-in therefore left a saved placeholder that looked like a connected account. It was not proof of successful authentication. The native source has no automatic fictional-case seed; this cleanup also stops reading old caches whose origin was unmarked.

## New native behavior

- No bulletin JSON, case fixtures, web mock or retired monolithic Views.swift in native build resources. The design preview/test fixtures remain outside the native target.
- R2 is checked first. If unavailable, the app fetches the approved `armanckeser/visa-bulletin-data` upstream directly over the shared cookie-free transport. This temporary fallback downloads the full history (about a few MB on first fetch), rather than pretending R2 works.
- All three public-data screens share the same normalized result. The source row/sheet explicitly identifies R2 or GitHub and the last successful check. No successful network/cache means an empty/error state, never a sample.
- Only network-produced data is saved to `network-bulletin-v2.json`. Old `bulletin.json` is not loaded. Source timestamps describe a download/check, not the bulletin's publication time. Missing USCIS chart rules remain unknown.
- A sign-in draft exists only in memory. The account is saved after an official authenticated case read succeeds. Closing a new draft also removes its unused WebKit store. Existing confirmed account sessions remain isolated.
- Missing authentication/HTTP 401 opens the official sign-in WebView for that account. Only an identified website challenge opens interactive verification; a generic 403 or maintenance HTML is an ordinary response failure, not proof of expired authentication. Other network/server errors retain cases and report the failure. MFA and challenges are completed by the user, and the app then opens My USCIS and syncs automatically; Retry sync is a recovery action.
- `official-cases-v2.json` is the only new account/case cache. Legacy UserDefaults accounts and unmarked `cases.json` are not imported. Previously displayed placeholders disappear; existing installations need to connect their real accounts again. Legacy files are not read or silently treated as verified data.

Official website scraping is **still not implemented**. Opening “View official bulletin” is a link, not a scrape. A scheduled R2 publisher and contribution ingestion are **still not deployed**. No personal case information is sent to R2 or GitHub.

## Populate R2 with actual upstream data

Run in the primary project after applying this update:

```sh
npx wrangler@4 login
python3 scripts/fetch-upstream-bulletins.py
python3 scripts/publish-bulletins.py --source .build/upstream-bulletins.json --publish
```

The fetcher downloads and validates the current upstream dataset. The publisher requires an explicit source file; there is no default fixture to accidentally publish. Review the imported snapshot before publication. The publisher verifies uploaded shards through the public URL before replacing the manifest. These commands do not install a daily scheduler or prove independent official-cell verification.

## Verification

`sh scripts/check-ios.sh` includes account-draft, failed-sync, confirmation, source-marker and isolation checks. `sh scripts/check-bulletin-sync.sh` tests cold starts with no snapshot, R2/real-upstream fallback, source labels, total failure, hash integrity and existing delta caching. The task additionally normalized the actual downloaded upstream dataset: 135 months through 2026-12.

`python3 scripts/check-native-data.py` checks target resources. `sh scripts/build-ios.sh` repeats this before building and scans the resulting app bundle afterward. The project generator preserves the existing signing team's build settings. Full build/device USCIS login and runtime sheet behavior still require the user’s Xcode environment; macro plugins/CoreSimulator are restricted in this task. SDK expression typechecking without those macros is a limited check, not a simulator result.

Automatic handoff and the full case UI/parser supersede the earlier manual case-list step: [CASE-PARSING-AND-UI.md](CASE-PARSING-AND-UI.md).

## MFA handoff repair — December 3, 2026 (Pacific)

The routing filter previously omitted `/auth`, and could treat the MFA page's portal link or sign-out marker as permission to advance. It now waits on `/auth`, nested/trailing/case/encoded variants, and other explicit MFA paths, even before a code field renders. Password/OTP fields also block routing. The coordinator rechecks the live URL after a probe; all account-origin SSO clicks and dashboard fallback navigation run inside the same JavaScript authentication guard. A failed/blocked click no longer falls through to a native forced navigation. Case APIs cannot be read on an MFA route.

After successful MFA leaves the auth page, dashboard routing resumes, follows the official SSO handler, and synchronizes only on the authenticated case site. Offline regression checks cover pending MFA with misleading signed-in/portal evidence, stale probes, guarded dashboard fallback, no case API calls during MFA, and successful handoff afterward. No real account login or MFA code was used in those checks.

## Post-MFA applicant landing repair

The login entry is `https://myaccount.uscis.gov/sign-in`; the user completes MFA at `https://myaccount.uscis.gov/auth`. After the site leaves authentication, observed SSO links still use their original click handler. The dashboard fallback now targets `https://my.uscis.gov/account/applicant`. If SSO first lands at `https://my.uscis.gov/`, an unblocked root probe explicitly advances to the protected applicant route without depending on an English My Cases link. USCIS retains responsibility for enforcing the authenticated session.

The old root behavior waited for a link or receipt that the landing page might never render. The probe now also recognizes the applicant link by pathname regardless of label language. An applicant self-link cannot reload the page while cases render. Before app-driven navigation or sync, the coordinator verifies that the live origin/path still matches the probe and the WebView is not loading, preserving the existing live MFA guard and rejecting stale root probes. Credentials/OTP values are never read.

Validation uses offline Swift routing tests and the actual injected JavaScript in a DOM test harness: root without links, root challenge, localized applicant link, self-link, stale probes, and pending/completed MFA. This does not constitute a live account/MFA or WebKit SSO test.

## Expired-session suspension and paired case endpoints

Each discovered receipt starts `/account/case-service/api/cases/{receipt}` and `/account/case-service/api/case_status/{receipt}` concurrently inside the same isolated account WebView, using same-origin credentials. Only one receipt pair is active at a time. A 401/419/440, observed official authentication redirect, identified challenge, or unexpected 403/non-JSON response aborts the companion request and ends the batch. Only the first two are sign-in expiry; an identified challenge requests verification; other unexpected responses preserve session access. No request for later receipts is started after that result. Requests already sent cannot be unsent.

On confirmed sign-in expiry, the coordinator suspends further reads for that account. Interactive verification does not persist an expired-session flag. `CaseWorkspace.sessionAccess` persists the blocked account IDs, so automatic refresh after relaunch does not keep hitting known-expired sessions. Other accounts and public bulletin data remain independent. A new explicit login workflow may perform a read after the protected case page is reached; an unsuccessful login-sync stops automation and presents Sign In Again instead of recursively starting another login/API cycle. Confirmed sync clears the saved suspension. Cached cases remain visible.

Suspension blocks API calls, not the login UI. On launch, becoming active after backgrounding, or pull-to-refresh, a known-blocked account opens the official USCIS sign-in WebView immediately and queues other blocked accounts. It is not appended to the Sync needs attention alert. If login/MFA is already open, activation/refresh leaves that flow in place and makes no extra case API request. Root uses a scene-phase task to refresh on activation; there is no case polling timer. Genuine non-authentication sync errors retain their existing error reporting.

The Jurisdiction card sits directly after Application Information. Settings now supplies its live AppStorage language as the sheet's locale; root locale also wraps all presentations rather than only the tab content. This updates native localized controls and section headings without resetting navigation or login state. The mock preserves Settings after language selection and mirrors the card order.

Follow-up validation: the normal native target built successfully in Xcode at 2:01 AM Pacific on December 4 with two existing warnings. Domain/session tests, 34 injected-script checks and 62 mock checks passed, including expired-session login presentation, settings localization and jurisdiction ordering. The lifecycle refresh is armed on launch or entry into background, consumed on activation, and not rearmed by a transient inactive state. Actual cookie-expiry and language-picker behavior has not been exercised on a real account/device in this pass.

`CaseRecord.officialStatus` stores the untouched status response and capture time separately from the original cases payload. The response receipt must match the requested receipt. The user-supplied schema confirms `statusTitle`, `statusText`, `jurisdiction` and `jurisdictionDescription`. Official title takes priority over event-derived headings; official description appears before Explanation in Case Status. HTML anchors/tags are converted into inert text. An independent Jurisdiction box displays the code, returned office description and capture time. Missing fields remain unavailable. An optional status endpoint transport/HTTP failure retains its prior snapshot and timestamp; a successful response with missing fields replaces the prior snapshot and does not assert an old office as current.

Validation: offline paired-endpoint tests cover either endpoint expiring, cancellation of its companion, remaining-receipt suppression, optional endpoint failure and receipt mismatch. Swift tests cover plain-text status rendering, separate office fields, persisted suspension, account isolation, successful reauthentication and sparse status behavior. Xcode's normal USCISTracker target built successfully at 1:49 AM Pacific on December 4, 2026 with the two existing warnings. The API schema is validated against the supplied response; a live account/cookie-expiry run remains unverified.

## Persistent browser recovery — December 13, 2026

Audit: confirmed accounts already use `WKWebsiteDataStore(forIdentifier: account.id)`. Account IDs survive workspace saves/relaunches; confirmed profiles are removed only when their account is removed. Cancelling a never-confirmed new account still removes that unused draft profile. No cookie export/import, nonpersistent account store, or clearing-on-expiry was found. WebKit continues to own all IdP/portal cookies and website storage; no cookie values or credentials are logged or exported. The existing user-agent configuration is unchanged.

Fixed: new WebViews previously navigated immediately to sign-in, and the reader interpreted any non-portal URL after a short wait as expired. They now start at the protected applicant page in the same saved profile. A bounded 20-second page/SSO recovery follows observed official links with live MFA guards and at most two navigations per target, without any case API call until the portal is ready. Timeout, unrelated redirects and malformed responses do not persist expiration. The full batch still stops when an endpoint rejects the session.

Reopening/retrying a login sheet preserves an in-flight navigation, password/MFA route or IdP dashboard. Confirmed expiration still opens the account browser on launch/activation/manual refresh without repeatedly calling case APIs; it first allows the retained IdP state to restore SSO. Old saved suspension flags remain safe and can clear after successful sync. Generic 403/HTML failures do not trigger login or MFA. Identified Cloudflare challenges remain interactive; only confirmed sign-in failure persists a blocked-account flag. No timer, heartbeat, session-lifetime extension or MFA bypass was added.

Offline verification: 47 injected-script checks cover generic versus identified challenge HTML, true authentication redirects, batch aborts, paired endpoints and pending MFA; native domain checks cover browser-recovery destinations, in-flight SSO preservation and untrusted-origin rejection. All 66 mock checks and the native data-boundary audit pass. The production WebKit adapter and domain source typecheck against the iOS SDK. Real-account cookie lifetime, trusted-browser retention across termination/relaunch, and USCIS risk-based MFA remain device/server integration checks; they have not been exercised during this change.

Native validation: the full normal USCISTracker target (with CaseWidgets) was built in Xcode during this change. Direct command-line full-target typechecking was blocked by the local SwiftUI macro plug-in response, while the production USCIS WebKit adapter typecheck passed. No build was installed or launched on the physical phone, and no real account was used to test session restoration.
