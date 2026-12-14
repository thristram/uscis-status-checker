# USCIS project instructions

- Native iOS implementation is authorized. Maintain the interactive mock and spec together. Track partially implemented and unverified integrations explicitly; do not claim live USCIS/R2 or simulator validation without evidence.
- For subsequent tasks, check Codebase Memory index_status first, then search_graph / trace_path for relevant symbols and dependencies. Check coverage of evidence paths; read the necessary source before editing. Use exact rg searches for excluded, partial or stale ranges.
- Index name: uscis-status-checker. Re-index with the actual checkout path after relocation; never assume the previous absolute path still applies.
- Edit design/mock/, not generated dist/. Run npm run build and npm run check after changes.
- UI primitives belong in design/mock/js/ui/ and styles/components.css. Features reuse switchMarkup, icon, receiptMarkup, statusPill and bulletinFilters.
- All public-data HTTP requests go through HttpClient / SnapshotRepository. No feature may create an independent network or WebView/session stack.
- Native architecture boundaries are defined in docs/ARCHITECTURE.md. USCIS auth, cookies and case data stay on-device and per-account isolated. Bulletin CDN requests never inherit USCIS credentials.
- Read docs/SETUP.md and docs/R2-SETUP.md before deployment or infrastructure work. Keep .env files and secrets out of Git. .env.example must contain placeholders only.
- Preserve the existing Sites project and audience. .openai/hosting.json identifies the design preview, not the future bulletin service.
