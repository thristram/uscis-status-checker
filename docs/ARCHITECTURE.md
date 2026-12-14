# Architecture and module ownership

Status: design decision, native implementations pending review.

## Read path and service decision

Use a small publisher service, with direct CDN reads. The app reads public JSON from an R2 custom domain behind Cloudflare Cache; no Vercel endpoint or Worker invocation is needed on the normal read path. One Scheduled Worker checks the selected upstream daily, validates data and publishes versioned objects. A later contribution endpoint accepts public candidate data into a separate private bucket. It never receives USCIS cookies, personal receipt numbers or case JSON.

```mermaid
flowchart TD
  U["GitHub upstream"] --> P["Scheduled publisher"]
  P --> R["Public R2 releases"]
  R --> C["Cloudflare CDN"]
  C --> A["Native app cache"]
  A --> Q["Contribution validator"]
  Q --> B["Private candidates"]
  B --> P
```

The contribution arrow carries only public bulletin content from an explicit official refresh. Publisher verification remains independent; crowd submissions cannot directly change a public version.

## Native module boundaries

| Layer / owner | Responsibilities | Must not do |
| --- | --- | --- |
| App composition | Dependency construction, routing, lifecycle, environment config | Hide service construction inside screens |
| Features | Cases, priority date, bulletin, history, settings and widgets | Instantiate URLSession, WKWebView or independent caches |
| Domain | Models, calendar-date arithmetic, eligibility rules, stage/event semantics, repository interfaces | Import UI/networking frameworks |
| HTTPClient | Public requests, cancellation, timeouts, conditional requests, transport errors, bounded retry | Attach USCIS cookies to public CDN requests |
| OfficialSessionCoordinator | Per-account website data store, official navigation, login/MFA/challenge/expiry, same-origin authenticated reads | Read passwords, share account cookie jars, upload auth |
| CaseRepository | Combine per-account authenticated source with encrypted local snapshots | Infer success from a cookie alone; erase cache on one account failure |
| BulletinRepository | CDN manifest/version resolution, month/history shards, local cache, last valid data | Trust a client contribution as canonical |
| Storage adapters | Keychain/secure metadata, database/files, widget App Group snapshots | Log secrets or copy auth into shared widget storage |
| Design system | Platform switches, circular navigation actions, semantic icon keys, badges, spacing/type tokens | Reimplement a control independently for every feature |

iOS target structure: `App/`, `Features/`, `Domain/`, `Data/`, `Infrastructure/Networking`, `Infrastructure/OfficialWeb`, `Infrastructure/Storage`, `DesignSystem/`, `WidgetExtension/`. Android uses matching responsibilities in Kotlin/Compose, with system-native controls; shared JSON contracts and acceptance fixtures are platform-neutral.

Public HTTP and authenticated USCIS traffic have different credential policies. Share request/error abstractions where useful, but preserve the coordinator's account isolation and WebView-only path when required. Do not use one cookie-enabled global singleton for everything. Feature tests inject repositories and clocks; adapter integration tests verify the actual OS behavior.

## Mock ownership today

| Path | Current role |
| --- | --- |
| `design/mock/js/app.js` | Preferences, localization, routing and interaction coordinator |
| `design/mock/js/screens/` | Page rendering grouped by feature |
| `design/mock/js/ui/components.js` | Shared headers, receipts, badges, filters, progress and timeline items |
| `design/mock/js/ui/controls.js` | One `switchMarkup` preview adapter |
| `design/mock/js/ui/icons.js` | Generated local Font Awesome subset and one `icon` lookup |
| `design/mock/js/infrastructure/http-client.js` | Public-only HttpClient and snapshot repository |
| `design/mock/js/legacy-engine.js` | Retained fixture engine and simulated action fallback; design-only compatibility layer |
| `design/mock/styles/components.css` | Shared switch/glass/icon/alignment/badge rules |
| `design/spec/` | Current spec and prior review archives |

The mock uses ordered plain scripts to remain buildless in the browser. This compatibility engine is not a template for the native implementation. No production auth code or service code is implied by a mock interaction.

## Data / release contract

- `/v1/manifest.json`: small pointer to a release and shard metadata, `public, max-age=300`; revalidate with ETag.
- `/v1/releases/<sha>/months/<YYYY-MM>.json`: both chart families for the requested month.
- `/v1/releases/<sha>/history/<kind>/<country>/<category>.json`: selected series only, not all history on every refresh.
- Release objects: `public, max-age=31536000, immutable`, content type `application/json`, deterministic SHA-256 metadata. A corrected publication gets a new release path.
- Upload and verify every shard first, update manifest last. A failed job leaves the previous manifest active. Record upstream commit, schema, coverage, fetched/verified timestamps separately; Git commit time is not official release time.
- Canonical schema must preserve date / C / U / missing, raw historic category identities and independent USCIS filing-chart rules. Current bundled upstream snapshot is a fixture; the proposed normalized contract is not live.
- App checks the manifest only when stale or explicitly refreshed; unchanged versions use local data. Load only selected shards, deduplicate in-flight work, respect Retry-After and preserve old results on error. No cache-busting random query strings.

## Reliability and verification

Upstream outage/challenge: keep the last valid release, bounded exponential backoff and a visible stale timestamp. Do not automate solving challenges or reuse a user's challenge token on a server. Device challenge sessions remain device-local. Recently published months are rechecked to detect revisions; historical backfill is a separate rate-limited job.

Client candidates are untrusted: allowlist source hosts, bound payload size, reject personal/auth fields, deduplicate by hash and independently verify before promotion. Keep the candidate bucket private with a proposed 30-day retention rule. Do not use browser CORS as an authorization mechanism.

Sources and infrastructure steps: [R2 setup](R2-SETUP.md). Final budgets depend on workload and selected Cloudflare plan; free egress does not make operations or CPU free.
