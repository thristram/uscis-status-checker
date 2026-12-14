# Native UI repair and cloud handoff — 2026-12-02

**R2 status update:** the initial history import is now published and verified. Earlier 404/unseeded status below is historical; see [current import evidence](BULLETIN-HISTORY-IMPORT.md).
**Superseded data/login behavior:** see [LIVE-DATA-AND-LOGIN.md](LIVE-DATA-AND-LOGIN.md). Native bundled snapshots and pre-login saved accounts have been removed.

This repair aligns native screens with the existing v0.4 interactive mock. It does not replace that mock with the screenshots of the earlier native build.

## UI changes to review on device

- Compact page title and one circular system-glass settings action; no second glass layer from toolbar grouping.
- Grouped canvas and separate rounded cards in light/dark mode. Priority profile, personal status, paired cutoff rows and source details have distinct hierarchy.
- Chart A/B first, then one row of Employment/Family, month and birthplace menus. Labels stay on one line.
- Employment bulletin uses friendly category labels and compact rows, keeping the current ten categories visible at normal text sizes on a typical iPhone. Accessibility text is allowed to scroll; physical-device review is still required.
- Positive/negative movements have horizontal and vertical inset. Unchanged stays unboxed and secondary.
- History uses a chart card, category menu, a year/month cutoff axis increasing upward, PD reference, broken segments at C/U/missing data, and a separate monthly-record card. A bulletin row opens history with the same month/country/chart selection.
- USCIS sign-in starts at https://myaccount.uscis.gov/sign-in . Case API requests remain restricted to the authenticated My USCIS origin and its WebKit session.

## What cloud sync means in this source

`BulletinConfiguration.baseURL` points to the user-provided public development endpoint:

https://pub-5d9874c5e6e04631bca5e28e46013887.r2.dev

The existing bucket is `uscis-status-checker`. The S3 API endpoint is for authenticated uploads, not app reads. No access key is included in the app or this repo.

The app checks `/v1/manifest.json` on launch and on pull-to-refresh. Foreground checks are throttled for five minutes; an explicit pull bypasses that throttle. Manifest ETags apply during a running process. Month hashes match the bundled/saved snapshot, so identical data uses a single manifest request and no month downloads. Only changed months download. SHA-256, byte count, schema, dates and same-origin paths are validated; failed transactions preserve the last saved snapshot. This checks transport integrity, not the legal correctness of upstream data.

The source sheet distinguishes saved data, last successful cloud check and failure. Missing USCIS filing-chart selections remain unknown. Public bulletin requests use a cookie-free transport. Personal case data is never sent to R2.

## Publish the initial snapshot

After applying this update to `/Users/thristram/Developer/uscis-status-checker`, run there:

```sh
npx wrangler@4 login
python3 scripts/fetch-upstream-bulletins.py
python3 scripts/publish-bulletins.py --source .build/upstream-bulletins.json --publish
```

The first command opens Cloudflare login on your computer; do not put credentials in chat. The publisher prepares and validates 135 public month shards from the included snapshot, uploads each immutable shard, verifies it through the public URL, then publishes the manifest last. A failed shard blocks manifest publication. An identical already-public manifest makes the command a no-op. Old releases are not deleted. An updated manifest may remain cached for up to five minutes.

Dry run without network writes:

```sh
python3 scripts/publish-bulletins.py --source .build/upstream-bulletins.json
```

**Current deployment status:** before this repair the manifest URL returned HTTP 404. No upload or scheduled job has been executed by the assistant. Running this script seeds a dated snapshot; it does not install daily upstream updates. A scheduled publisher and independently verified contribution ingestion remain future service work. Keep the prior manifest if upstream parsing/verification fails.

For production, bind an R2 custom domain and enable caching for JSON as described in R2-SETUP.md. `r2.dev` has rate limits and no production CDN cache. No Vercel proxy is involved.

## Verification and remaining limits

- Run `sh scripts/check-ios.sh` (domain) and `sh scripts/check-bulletin-sync.sh` (real snapshot/hash reuse, delta fetch, ETag/304, corrupt/invalid payloads, origin failures).
- All active Swift source syntax was parsed. SwiftUI view expressions passed an additional SDK typecheck using the SDK’s classic State wrapper through a temporary alias and omitting Observation macro expansion; this is not a full-build or runtime result.
- Run `sh scripts/build-ios.sh` outside the task sandbox, then review all four tabs in simulator/device, including light/dark and larger text. In this task the full build is blocked by sandboxed Swift macro plugins and CoreSimulatorService; it has not passed here.
- USCIS end-to-end login, two isolated accounts and portal DOM/API compatibility still require device testing. This repair does not implement the pending widget extension, all stage/status interpretations, full translation review or Android.
