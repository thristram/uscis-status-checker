# Bulletin publisher / contribution service

Proposed small Cloudflare Scheduled Worker, not implemented or deployed. Daily upstream fetch -> deterministic normalization -> schema/source validation -> immutable public R2 release -> manifest update. Read traffic bypasses this service and uses CDN directly.

A future contribution endpoint is isolated from public reads, rate/size limited, and writes only untrusted public bulletin candidates into a private bucket. It cannot accept USCIS account sessions or personal case payloads. Independent verification precedes publication.

Start from docs/ARCHITECTURE.md, docs/R2-SETUP.md and packages/contracts/README.md when implementation is authorized. Do not add a Vercel proxy or a permanent server for static JSON.

Manual bootstrap now exists: `scripts/export-bulletins.py` validates and builds immutable shards; `scripts/publish-bulletins.py --publish` uses Wrangler authentication and publishes the manifest only after public shard verification. See `docs/UI-REPAIR-AND-CLOUD.md`. This is a dated snapshot publisher, not the scheduled upstream synchronizer.

The one-time 135-month history import is now published and publicly verified. It includes official monthly USCIS choices, category/country exceptions, and date evidence with unknown original release dates left null. See [import evidence](../../docs/BULLETIN-HISTORY-IMPORT.md). No scheduled Worker was installed.

Scheduled sync is implemented as `.github/workflows/sync-bulletins.yml` plus `scripts/sync-bulletins.py`, using bucket-scoped R2 S3 credentials. It preserves imported official evidence, skips unchanged public data, and verifies public immutable objects before manifest-last promotion. It is not activated until the default-branch workflow and secrets are configured. See [configuration](../../docs/GITHUB-ACTIONS-R2-SYNC.md).
