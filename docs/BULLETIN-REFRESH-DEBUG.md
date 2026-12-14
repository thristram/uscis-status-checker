# Bulletin refresh investigation — December 3, 2026 (Pacific)

**R2 status update:** the initial history import is now published and verified. Earlier 404/unseeded status below is historical; see [current import evidence](BULLETIN-HISTORY-IMPORT.md).
## Verified deployment state

- Public `https://pub-5d9874c5e6e04631bca5e28e46013887.r2.dev/v1/manifest.json` returned HTTP 404. This proves the app's required public manifest is unavailable; it is not an inventory of every private bucket object.
- `LiveBulletinRepository` falls back to GitHub when R2 fails, and reports GitHub as the source. Device official-page refreshes update only the local cache; they do not publish to R2.
- Downloaded and validated the actual approved GitHub JSON: 135 months, October 2015–December 2026. `publish-bulletins.py` dry run prepared immutable month shards and manifest under `.build/bulletin-public`. No design fixture is used for this prepared publication.
- Wrangler `whoami` reported not authenticated. No remote upload was attempted. Login is required before running the documented `--publish` command. No daily scheduler is deployed.

## Browser defects corrected

The former public coordinator used a fabricated iPhone OS/Safari UA, loaded in a hidden 1×1 WebView before moving it into a sheet, blocked `about:srcdoc` subframes, and waited for `isLoading == false` before examining HTML. A challenge can keep subresources loading, so that last condition can prevent progress detection. Cloudflare's terminal “Sorry, you have been blocked” response was also not classified correctly.

The coordinator now uses WebKit's real default UA, explicit JavaScript support and an isolated nonpersistent public data store retained across refreshes during this app process. The browser opens at full size before navigation. Sequential reads stay in that same browser. Committed-DOM inspection does not wait for all resources. Block pages, navigation errors and WebKit process termination produce failure rather than an indefinite spinner; cancellation and the 180-second page deadline remain. These are compatibility and error-handling fixes, not a guarantee that a website will allow the connection.

Official guidance:

- https://developers.cloudflare.com/turnstile/get-started/mobile-implementation/
- https://developers.cloudflare.com/cloudflare-challenges/reference/supported-browsers/

A live public HTTP check returned HTTP 403 with Cloudflare's terminal block page. No production challenge was solved by automation. Real-device challenge completion still needs manual verification.

## Monthly publication dates

The GitHub dataset schema contains `bulletin`, `chart`, `kind`, `category`, `country`, `status`, `date`. The `date` column is the visa cutoff, not the bulletin publication date.

- https://github.com/armanckeser/visa-bulletin-data#schema
- December official bulletin: https://travel.state.gov/content/travel/en/legal/visa-law0/visa-bulletin/2027/visa-bulletin-for-december-2026.html

The December bulletin ends with `CA/VO: November 13, 2026`. That is an official document date; the page does not identify it as the first public website release time. The archived December HTML also has no `datePublished` or `article:published_time` metadata. Do not use that document date, PDF creation date, HTTP Last-Modified, Git commit, or today's fetch date as a confirmed public release timestamp.

For exact publication history, collect dated official release notices/email distributions where available. For new months, a scheduled observer can separately record `firstObservedAt` and content-change observations; those must be labeled as observations, with source URLs and timestamps. An import today cannot recover historical first-observation times. A historical source or manually verified release notice is still needed for each missing month.

The native model already accepts optional explicit `publicationDates`. This repair closes a data-loss gap: the exporter and R2 manifest reader now preserve and validate that field. Missing dates remain missing; no dates were invented for the prepared upstream export.

## Validation

- Executable domain checks include terminal block vs interactive challenge, Unicode challenge text, passive Cloudflare scripts on valid pages, supported challenge frame schemes, and official-only top-level navigation.
- Bulletin network checks cover publication metadata preservation and rejection of impossible dates before shard downloads, plus existing atomic refresh, integrity and fallback checks.
- Exporter checked with the real upstream data: explicit publication metadata survives export, changes the release hash, and rejects impossible dates. The sample date used by this isolated test is not added to publication data.
- Xcode GUI build succeeded at 5:07 PM Pacific for the current iOS device destination. The CLI build remains limited by sandboxed macro/CoreSimulator services. This is build validation, not a live website verification result.
