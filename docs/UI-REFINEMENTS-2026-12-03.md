# Case and bulletin UI review, 2026-12-03

Implemented in the native iOS sources and editable design/mock; the current specification has matching requirements in section 14.

- Title Case for English page/table/section headings, preserving minor words and acronyms. Larger section titles; semantic fonts and native light/dark colors.
- Cases: Number (Name), status and localized numeric RD, leading circular native sorting menu. RD and recorded-stage order both support ascending/descending. Pinned cases stay first; unknown dates last; ties retain source order.
- Detail: larger receipt with direct copy icon, discrete stage dots and attention triangle, green completed stages/blue active/red denial/yellow attention. Case Status row expands into available official status and explanation; absent official status is never synthesized. Smaller outlined timeline chips/code font and removed per-event raw record disclosure. Notice metadata uses an icon tile, top title/date and divided metadata row. JSON buttons fill the available content width.
- Bulletin: centered fixed-ratio columns, readable dates, larger rounded container, Current pills and padded movement capsules. Standard date cells use one line with bounded scaling; accessibility sizes may wrap/stack.
- History: no month dropdown; value in trailing chart metadata; selection crosshair/focus; padded priority-date toggle item; independent record-year selector with at most twelve rows and publication subtitle.

## Publication metadata

The existing downloaded bulletin schema does not supply official publication dates. Optional `publicationDates[YYYY-MM]` roundtrips in the snapshot model; when unavailable the UI says Not provided. Snapshot/fetch dates and the first of a bulletin month are never substituted. No new network service or scraping integration was introduced.

## Evidence and limitations

Xcode built and launched USCISUIInspection with the actual feature views and the supplied local response on iPhone 18 Pro / iOS 27.0. Device Hub screenshots showed the new My Cases layout and sorting icon, updated case detail/progress/status row/timeline, History filters/trailing value/PD card, and the centered bulletin table. Input to the phone canvas intermittently failed with noWindowsAvailable. A simulator-only opt-in UI_INSPECTION_PAGE launch route was used to inspect endpoints, not to claim successful taps/gestures. Normal app source never sees this route.

A local in-app-browser review exercised the Attention scenario and Case Status disclosure, confirmed the yellow warning node and two explanatory sections, and changed Record Year to 2025 with exactly twelve 2025 rows. Mock selection guides and ordering also have automated checks. Native clipboard tapping, live chart dragging, offscreen notice/JSON actions, Dynamic Type extremes and physical-device behavior have not been interactively verified in this pass. USCIS login remains excluded by request.

The native shared views compiled via Xcode, with the real State/Observable macros. A separate temporary macro-free SDK type check also passed before the final layout refinement; it is not an application build. Domain/parser/workspace/portal regressions, ordering/publication checks, performance budgets, 19 bulletin repository checks and 48 mock checks passed. No fixture data was added to the normal app target.

Chart geometry is stored as non-observable, lock-protected hit-test information to avoid preference-to-State-to-layout feedback. Axis label anchors are explicit standard points. Timed inspection touring remains disabled by default. One-page inspection environment settings used during review are removed from the generated shared scheme at completion.

The existing hosted design preview has not been republished in this change; reviewed mock changes are local source/build output.

Final shared-view build: Xcode launched the revised real-feature inspection app (process 70909) successfully. Device Hub showed fixed 24%/38%/38% bulletin columns and single-line dates, header alignment, Current pills, and rounded arrow/day movement badges. Final normal-scheme inspection environment is regenerated without UI_INSPECTION_PAGE and with timed touring disabled. The synthetic performance recheck remained under 1 ms for case presentation and about 1.7 ms for full history date work.


## Follow-up: detail alignment and single-color progress

The latest user revision supersedes the earlier mixed green/blue progress requirement. The entire reached track, completed nodes and current node now use the current status tint; only future stages are gray. Active blue, terminal green, denial red and attention yellow share one implementation; attention retains its warning triangle.

A shared TableType hierarchy is used by Cases and detail: title 17pt semibold, subtitle/content 15pt secondary, tags/dates 13pt; codes use monospaced 13pt. Case Status now uses the same row-title style as My Cases and only a 44pt hit target, without extra vertical padding. Detail cards retain the shared 18pt inset. Status metadata is a single gray row with accessible fallback; timeline title/code share one row with trailing code, category/date align below, descriptions use the same content font and rows have separators. Duplicate status-header code has been removed. The web mock follows the same tokens, tint rules and alignment. Per-event raw-record sections remain omitted, as previously requested.

Follow-up evidence: Xcode built and ran the revised USCISUIInspection feature views on iPhone 18 Pro / iOS 27.0. Device Hub confirmed the compact status row, single-row filed/elapsed/updated metadata, single-tint progress and aligned timeline. Timeline times now omit year and repeated timezone suffix; the zone selector identifies the zone, while full timestamps remain in application information and JSON. App-derived record-update chips use compact labels rather than pretending to be USCIS event codes. The local dark mock was visually checked for timeline separators and title/code/category/date alignment. Expanded navigation buttons remain accessible, and five separate progress-label columns avoid end-label collisions. The generated scheme was restored without a one-page launch override. All 50 mock checks, Swift syntax parse, target data-isolation check and UI performance budget passed. The hosted preview remains unchanged.


## Follow-up: edge spacing, connected timeline and stable chart labels

Detail cards now expose an optional vertical inset and use zero at every detail call site; row content owns its padding. Information/flag rows use 15pt semibold labels and a 54pt minimum content row height. Notice and expandable record rows retain their own equal vertical spacing. Case Status ends at its 44pt row boundary with no extra card inset. JSON actions use 15pt semibold text, 44pt height and a 14pt corner radius. Receipt text aligns with the native large-title edge, moves closer to the title and uses the same secondary-label color as its overlapping-square copy icon.

Timeline rails are drawn behind the whole row, joining adjacent row boundaries; markers cover the rail at each node. Separators start at the title gutter. Stage nodes and labels now share their horizontal coordinate calculation, correcting the Checks offset. Bulletin category/date/Current text is reduced from 17pt to 15pt, table headers to 15pt and comparison text to 12pt. The local web preview uses 13pt headers, 15pt dates and 12pt comparisons.

History's chart comparison uses a single Text/capsule representation for all states, without arrows, with a gray Unchanged state and common font/padding/minimum 28pt height. The separate bulletin comparison style is preserved. In browser interaction, selecting November 2026 changed Unchanged to +14 days while the movement badge stayed 28px and the chart heading/meta stayed 87.5px. Detail card container top/bottom padding measured zero; all eight application rows measured approximately 54px. JSON buttons measured 15px text/44px height.

Xcode built the actual revised shared views, then launched the isolated inspection target on iPhone 18 Pro / iOS 27.0. Device Hub visually confirmed connected timeline rails/title-aligned separators, centered Checks label, compact Case Status, aligned raised subtitle/gray copy icon, reduced bulletin type and the native gray Unchanged capsule. Latest inspection process: 50312. Device Hub coordinate scrolling still reports noWindowsAvailable, so native chart dragging and offscreen detail actions were not interactively verified; those changes were reviewed in source and the local mock. Login testing remains excluded. Temporary endpoint launch settings were removed afterward. Hosted mock publication is not part of this pass.
