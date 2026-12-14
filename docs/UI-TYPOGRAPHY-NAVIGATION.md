# Readable typography and native navigation

Revision: 2026-12-02 Pacific. Implemented directly in `/Users/thristram/Developer/uscis-status-checker`.

## Implementation

- Audited My cases, case detail, priority date, bulletin, history, settings, priority profile/onboarding, source/interpretation/JSON sheets and the app-owned sign-in footer. Official USCIS website content is controlled by USCIS.
- Replaced fixed 9–14pt content text with semantic Dynamic Type styles: body/headline for primary content, subheadline for secondary content, footnote for metadata and badges. Receipt text is a scalable monospaced subheadline. Icons keep their own sizes.
- Shared page insets are 20pt, card insets 18pt and card corners 20pt. Main stacks use 16–20pt gaps. Table rows grow from 64pt and can scroll; longer dates and statuses wrap. At accessibility sizes, bulletin rows and detail metadata stack vertically. Progress labels fall back to the current full stage when they cannot fit.
- All four tabs and case details use native NavigationStack titles and toolbar items. Removed the hidden navigation bar and custom back row. The direct ScrollView content lets the system large title collapse into the centered navigation title.
- NativeBackStyle sets UIKit backButtonDisplayMode to minimal on containing navigation items. It retains the native back indicator, accessibility semantics, back menu and interactive pop recognizer without assigning a gesture delegate.
- Root horizontal drags switch tabs without wrapping. Chart drags remain chart interactions. Tab paging gestures are disabled while a case detail is pushed. The system handles back; after popping a case, a leftward drag from the trailing 32pt edge reopens that case if it still exists.
- Settings/Profile use native Form spacing and large titles. Official sign-in and utility sheets keep compact native navigation bars where appropriate.
- The editable mock and current spec share the new type/spacing guidance. The web preview approximates collapsing titles and swipe navigation; only the native version uses system navigation controls.

## Evidence and limits

- `npm run build` and `npm run check`: passed, 41 checks.
- Swift compiler syntax parsing: passed for all feature files.
- iOS Simulator SDK expression typecheck: passed for all domain, infrastructure and feature source using a temporary classic `SwiftUI.State` alias and omitting Observation macro expansion. The compatibility copies live only in `/tmp`; production source keeps its original State/Observable declarations. This checks SwiftUI API/type expressions, not macro expansion or rendering.
- Full `scripts/build-ios.sh` attempted: blocked by sandbox restrictions on `swift-plugin-server`/macro execution. The resulting macro errors and missing projected State values prevent a full build. No complete app or simulator validation is claimed.
- Browser preview attempted: local HTTP server binding was denied (`Operation not permitted`), so visual browser inspection did not run.
- Remaining device review: scroll-edge title transitions, minimal back label on push/pop, native interactive back/forward history gesture, root tab paging, chart selection isolation, larger Dynamic Type, long translated labels, light/dark appearance and safe-area margins. Live USCIS/R2 integration was not exercised.

## Xcode / Device Hub follow-up

The command-line failure was specifically the agent shell's sandbox rejecting `sandbox-exec` for Swift macro plugins. It is not a source requirement to remove State/Observation or disable macro protections. The same primary Xcode project was built and run through Xcode's normal UI on the connected iPhone 17 Pro Max (iOS 27.2.1). Xcode also built and launched the iPhone 17 Pro simulator (iOS 26.5).

Device Hub showed the native dark-mode case list, the new system large title/settings toolbar, card margins and official sign-in sheet. This exposed a centered applicant/status block: the outer card VStack now explicitly uses leading alignment, matching the mock. Xcode's Debug View Hierarchy captured the simulator onboarding screen, with native Form row insets and text bounds.

This is limited observed UI evidence, not a completed all-page interaction audit. Device Hub's simulator display remained at Connecting display; coordinate interaction with the physical-device stream failed in this session. A request was sent to close the official login sheet and open a cached case on the phone so detail inspection can continue. Scroll-collapse, native back label/gestures, all bulletin/history states and large-text layouts remain pending visual interaction checks.

The leading-alignment correction was rebuilt and redeployed through Xcode to the connected iPhone; Xcode reported Running USCISTracker on Fang’s 17 Pro Max. The current observed device screen is the automatic official sign-in sheet, so the corrected list and detail still require readback after dismissing it.

## Detail readback (2026-12-03 Pacific)

Device Hub readback confirmed the rebuilt case list applicant/status blocks are leading-aligned. The user then opened a cached I-485 detail on the connected phone. The unobstructed screenshot confirmed the native icon-only back indicator, trailing options control, large I-485 title, receipt subtitle, status card and timeline in dark mode. Card edges and section titles share the same page insets. The stage track had an additional 4pt horizontal inset relative to the card divider; that extra inset is removed in source. This last alignment adjustment has not yet been rebuilt. Scroll-collapse/gesture interaction and the other tabs remain pending, not implied by this screenshot.

Scroll readback: after the user scrolled the physical-device I-485 detail, Device Hub showed I-485 centered in the native compact navigation bar, icon-only back and trailing options controls, with timeline content scrolling under the system scroll-edge material. The visible timeline labels, codes, timestamps and section/card boundaries retained their alignment. This confirms the expanded/compact endpoint states; continuous animation and swipe-back/forward gesture behavior have not been observed.

Priority-date readback: Device Hub showed the physical-device dark-mode page with large native title, aligned profile/status cards, enlarged Chart A/B cutoff dates, padded movement badge, filing-rule row and history action. The visible content had no clipped date text or overlapping card text. The bottom source row was partly behind the floating tab bar at the current scroll position; end-of-scroll reachability remains unverified. No additional layout correction was identified from this frame.

Bulletin readback: the physical-device table had readable date columns and row/badge padding. The Employment filter hyphenated into two lines while adjacent menus stayed single-line. FilterRowLayout now reserves each menu’s natural width, shares remaining width and stacks menus when their combined natural width cannot fit. The mock/spec are updated alongside native source. This correction and the 4pt stage-track adjustment await a combined Xcode rebuild after the remaining page inspection.

Private-response inspection evidence has been removed; use synthetic fixtures only.

Final simulator readback: the rebuilt profile shows the persistent Priority date label with its value right-aligned. The rebuilt Visa Bulletin page shows Employment, month and country on one aligned row, readable date columns, padded movement badges and separated category rows. Thus all seven primary review pages were visually observed across the simulator tours (cases, detail, priority, bulletin, history, settings and profile), at default text size in light appearance. This is a visual endpoint review, not proof of every menu action, large Dynamic Type size, scroll-bottom reachability or swipe recognizer behavior. USCIS login was intentionally excluded per the user's instruction. The normal production target/resource guard and the existing native regression checks passed; mock build/check passed 41 checks.

## Navigation performance repair (2026-12-03)

The reproducible `sh scripts/check-ui-performance.sh` executable compiles only Domain and a test-only synthetic four-event case with `-Onone`. Before this repair, a presentation plus repeated visible status fields took 382.006 ms/pass; a complete 135-month date/movement workload took 60.233 ms/pass (five passes on this Mac). After immutable event/date snapshots and formatter-free date parsing, those workloads took 0.891 and 1.841 ms/pass. These are CPU computation measurements, not frame-rate or end-to-end navigation latency claims.

CaseDetail now constructs one presentation and one timeline/flag/notice collection per body evaluation. Calendar dates validate exact UTC components, while ISO timestamps use reusable Sendable format styles. A differential check of 1,207 distinct source calendar inputs found no changed date-only parsing results. Millisecond precision and offset timestamps have regression coverage. UTC previous-month arithmetic also fixes an existing local-time bug: March/May/December could skip a month when using a Los Angeles calendar with a UTC midnight input; the corrected comparison changes the benchmark checksum intentionally.

Horizontal swipes attach to page content instead of the TabView containing the native tab bar. A simulator pause during a tab touch showed SwiftUI UIKitGestureRecognizer.touchesBegan and Swift protocol-conformance work; that sample establishes gesture participation, not its total stall duration. Chart exclusion geometry lives inside the gesture modifier, equal updates are ignored, and NativeBackStyle avoids rewriting navigation items already set to minimal. The monthly record uses LazyVStack and reuses its month selection.

The inspection scheme no longer enables the timed tour by default. USCIS authentication is still excluded from this review. Post-repair evidence: Xcode built and ran the real-feature USCISUIInspection target on iPhone 18 Pro / iOS 27.0 (observed process 14710). Device Hub showed My cases and the Priority date tab endpoint after an actual tab tap. Continuous animation timing, every-tab interaction, chart gesture exclusion, and back/forward swipes remain unverified; a screenshot endpoint is not proof of no dropped frames. Subsequent computer-use reconnection returned cgWindowNotFound for Xcode and Device Hub, preventing further interaction in this session.

The final host computation recheck measured 0.679 ms/pass for case fields and 1.696 ms/pass for all history. The regression executable now uses a monotonic clock, fixed elapsed-day input, and generous 50/30 ms CPU-work limits. Calendar/parser/workspace/portal checks, 19 bulletin network checks, 41 mock checks, resource isolation, and diff whitespace checks passed. A normal-target command-line build was attempted separately and failed because sandbox-exec could not sandbox_apply for the Swift State/Observable macro processes; this is not recorded as a successful normal-target build. No protections were disabled. The earlier inspection build remains the actual Xcode GUI build evidence.
