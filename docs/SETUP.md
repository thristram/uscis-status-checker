# Setup guide

## Current phase

Initial native iOS source and Xcode project now exist; read IOS-IMPLEMENTATION.md. The app is not release-ready. The public R2 development URL is configured in native source; a one-time 135-month public data release has been uploaded and verified, including official USCIS historical filing rules and date evidence. No scheduled service has been deployed. A six-hour/manual GitHub Actions workflow is now prepared; enable it with [GITHUB-ACTIONS-R2-SYNC.md](GITHUB-ACTIONS-R2-SYNC.md). See BULLETIN-HISTORY-IMPORT.md. `apps/` and `services/` describe the implementation boundaries so production work starts from one agreed structure.

## Local tools

- Node.js 22 or later, npm, Python 3 and Git.
- Xcode and Android Studio are needed when native implementation begins, not to run this mock.

From the repository root:

```sh
npm ci --ignore-scripts
npm run build
npm run check
npm run preview
```

Open `http://127.0.0.1:8765/`; spec is at `/spec.html`. Stop preview with Ctrl-C. If the npm default cache is unwritable, use `npm ci --ignore-scripts --cache /tmp/uscis-npm-cache`; do not change system folder ownership.

The build copies `design/mock/` to `dist/` and renders the current Markdown spec. `dist/` is generated and ignored. The icon subset is already checked in; only run `npm run icons` after changing `scripts/build-icons.mjs`, then rebuild. Font Awesome packages are exact-version development dependencies; no remote icon CDN/kit is called at runtime.

## Preview controls

Desktop sidebar selects a page or case scenario. Fresh visits show onboarding, then signed-out cases. Choose Signed in / Two accounts to inspect fictional cases. Settings contains language, account filters, receipt hiding and widget preview. Refresh uses pull-down. Top-right controls approximate circular iOS glass buttons. Web switches have switch semantics and a native-style fallback; the future native clients use the actual system controls.

## Environment configuration

```sh
cp .env.example .env.local
```

The mock does not consume `.env.local` or contact R2. It documents the future configuration contract only. Public app configuration contains CDN URLs and schema version; publisher credentials belong in CI secrets or a server-side secret store. Never place R2 write keys, Cloudflare API tokens or USCIS cookies in native build settings shipped to users.

See [R2 setup](R2-SETUP.md) for manual bucket/domain/cache setup. The initial snapshot can be published using `python3 scripts/fetch-upstream-bulletins.py`, then `python3 scripts/enrich-bulletin-history.py` and `python3 scripts/publish-bulletins.py --source .build/exports/visa-bulletins-complete.json --publish` after Wrangler login. This is not deployment of a scheduled upstream service.

## Codebase Memory

Index the actual checkout path with `index_repository(repo_path=<absolute path>, name="uscis-status-checker", mode="full", persistence=false)`. Then use `index_status`, `search_graph`, `trace_path` and `get_code_snippet` before reading/editing the affected sources. Run `check_index_coverage` on evidence paths; use exact source reads for partial/excluded/stale ranges. The generated `dist/` and dependencies are intentionally excluded; index the editable source.

After moving to `/Users/thristram/Developer/uscis-status-checker`, re-index that path to update the stored root. Follow `AGENTS.md` on subsequent tasks.

## Publication

The existing private design Site is bound by `.openai/hosting.json`. Build first, push the exact source commit, package `dist/` with the Sites workflow and publish without changing the audience. The design Site is independent of the proposed R2 app-data infrastructure. App bulletin traffic must not be routed through this preview or Vercel.

## Native iOS

Run `sh scripts/check-ios.sh` for executable domain checks, and `sh scripts/build-ios.sh` for the unsigned simulator build. Open `apps/ios/USCISTracker.xcodeproj` in Xcode to select a simulator or a signing team for a device. See IOS-IMPLEMENTATION.md for environment blockers and outstanding integration work.

Current native data/login behavior: [LIVE-DATA-AND-LOGIN.md](LIVE-DATA-AND-LOGIN.md). Native builds have no built-in snapshot. Legacy unmarked caches are not migrated into the official-data namespace.
