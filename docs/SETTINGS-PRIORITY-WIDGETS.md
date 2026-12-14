# Settings, Priority Date and WidgetKit revision

This revision implements the December 3 request in native iOS and the editable mock/spec.

## Behavior

- One timezone setting in Settings; all displayed times use 24-hour notation without timezone suffixes. Date-only RD/PD remain calendar dates. Group travel authorization is no longer a displayed flag.
- Priority Profile is an inline Settings section. Profile links open that section directly. Welcome, Settings and Priority Date have no I-485 Filed field. Missing/invalid PD shows a setup splash.
- Cases sorting exposes Receive Date, Last Update and Status. Re-selecting a field toggles its arrow/order. Pins remain first and unknown timestamps last.
- Detail title and receipt share a 24pt leading edge and increased separation; copy shows adjacent Copied feedback. The 13pt date sentence emphasizes dates/counts. Notice title/date and metadata stack at the leading edge. Bulletin table fields use 13pt and at most two lines with tail truncation.
- Priority Date has profile/status/latest/current cards and full-width Refresh Dates/View History actions. Current-month assessment is independent of an upcoming latest month. Waiting is yellow, filing-open/closed/unconfirmed blue, final action current green. Missing filing rules are explicit. Publication dates are shown only when provided by verified metadata.
- Official refresh follows observed DOS bulletin links, parses/validates four tables transactionally and reads affirmative month-specific USCIS filing instructions. A separate nonpersistent public WebView handles website verification, then continues and dismisses. Cancel/failure preserves cached data. Private account cookies never enter this reader.
- USCIS login has one close action and no manual Sync toolbar control; successful automatic sync still dismisses after persistence.
- CaseWidgets is a real embedded WidgetKit extension. System App Intent configuration owns mode, case/account selection, N-day target (default 180) and optional applicant names. App has no widget editor/add flow. Declared families include Home Screen sizes and accessories; Extra Large is iPad-only. Application/form names are excluded. App Groups contain minimal display fields, never cookies or raw payloads. Timelines advance day counts at the selected timezone's midnight; deleted/unselected cases do not substitute other cases.

## Evidence

Xcode built the main app and embedded extension on iPhone 18 Pro / iOS 27.0. A missing extension bundle-version installation issue was corrected; installation subsequently succeeded. Xcode ran CaseWidgets and Device Hub showed the real medium widget on the Home Screen with the expected No Synced Cases state. The App Group snapshot file exists (schema 1, zero cases, no credential keys). App Intent metadata was generated. The inspection target cannot publish its supplied response into the normal widget group.

The separate supplied-response inspection target ran real Settings, Priority Date and detail views. Device Hub confirmed inline/aligned Settings sections, no filed toggle, four priority cards, aligned native title/receipt, highlighted date sentence and 15:14/15:00 timestamps. Local mock interactions exercised three-field sorting, Last Update, clearing/re-entering PD, setup-to-Settings navigation and inline Copied feedback. All 54 mock checks passed.

Domain tests cover four priority conditions, missing rules, cutoff equality, current/upcoming separation, timestamp ordering and timezone boundaries. Parser tests reject wrong-month pages, bad cells, external links and last-modified publication dates. Network tests cover complete official transactions, partial failure, retained history, unknown rules and cancellation. Widget contract/date checks, target isolation, existing portal checks and the UI CPU budget passed.

## Remaining environment/integration limits

- A direct HTTP read of the official DOS index returned a website challenge. Human verification and its continuation/dismissal have not been exercised end to end; live USCIS login remains excluded by request.
- Device Hub coordinate input reports windowNotFoundAtPosition. Native widget editing, all widget families with live records, native copy tapping and offscreen notice actions are not claimed as interactively verified.
- Physical signing reports PLA Update available: the developer membership must accept its current Program License Agreement before Xcode can update membership resources. The wildcard provisioning profile lacks the App Groups capability and group.app.uscistracker.shared. Simulator installation is verified; physical widget signing is blocked. No agreement was accepted or signing protection disabled.
- Codebase Memory's MCP tools are absent in this session. Both the installed 0.11.0 CLI and standard server refuse startup because chmod 0700 on /Users/thristram/.cache/codebase-memory-mcp is outside workspace write permission. XDG overrides do not redirect that coordination directory. The index was not refreshed. Relevant code was verified directly, and AGENTS.md retains graph-first instructions for sessions with the service available.
- The hosted design preview was not republished. Temporary inspection endpoint overrides were removed from the generated scheme.
