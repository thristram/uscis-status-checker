# ADR 0001: direct public bulletin CDN reads

Status: proposed implementation direction for review. 2026-12-02.

Decision: R2 Standard + custom-domain Cloudflare CDN for public reads, and a small scheduled Cloudflare publisher for sync/validation. No Vercel proxy on the app data path. Client contributions use a separate private quarantine bucket and independent verification.

Reason: the data is small, public and mostly immutable. Serving it through a dynamic app service adds a per-read dependency without improving case privacy or data correctness. Versioned shards and a small ETag-aware manifest reduce both origin operations and device traffic.

Consequences: configure JSON cache eligibility explicitly; publish immutable objects before the manifest; keep source and filing-chart completeness metadata; monitor operations and CPU rather than assuming free egress means free everything. R2/domain resources and Worker code have not been created by this design task.

Alternatives: R2 alone can serve static history but cannot perform daily normalization or accept candidates. GitHub-scheduled CI can replace the initial cron worker if measured Free-plan CPU is insufficient, while keeping the same R2/CDN read contract. Routing every app read through Vercel is rejected for this project's traffic/cost goal.
