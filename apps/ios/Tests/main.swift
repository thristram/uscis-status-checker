import Foundation
func check(_ value: @autoclosure () -> Bool, _ name: String) { precondition(value(), name); print("PASS \(name)") }
check(CalendarDate.parse("2026-02-30") == nil, "invalid calendar date")
check(CalendarDate.parse("2024-02-29") != nil, "leap date")
check(!CalendarDate.eligible(pd: "2022-06-15", cutoff: "2022-06-15"), "strict cutoff equality")
check(CalendarDate.eligible(pd: "2022-06-15", cutoff: "C"), "current")
check(!CalendarDate.eligible(pd: "", cutoff: "C"), "missing PD")
check(!CalendarDate.eligible(pd: "2022-06-15", cutoff: "U"), "unavailable")
check(CalendarDate.days(from: "2024-02-28", to: "2024-03-01") == 2, "leap movement")
check(CalendarDate.previousMonth("2026-01") == "2025-12", "month year boundary")
let originalZone = NSTimeZone.default
NSTimeZone.default = TimeZone(identifier: "America/Los_Angeles")!
check(CalendarDate.previousMonth("2026-03") == "2026-02" && CalendarDate.previousMonth("2026-05") == "2026-04" && CalendarDate.previousMonth("2026-12") == "2026-11", "previous month stays in UTC across short months and DST")
NSTimeZone.default = originalZone
check(CalendarDate.parse("1900-02-29") == nil && CalendarDate.parse("2000-02-29") != nil, "Gregorian century leap-year rules")
check(["2026-2-01", "2026-02-01Z", "2026-00-01", "2026-01-00", "2026-13-01", "2026-01-32", "0000-01-01"].allSatisfy { CalendarDate.parse($0) == nil }, "calendar dates reject malformed or normalized values")
check(CaseClock.parse("2000-01-01T12:00:00.123Z").map { abs($0.timeIntervalSince1970 - 946728000.123) < 0.000001 } == true, "fractional API timestamps retain millisecond precision")
check(CaseClock.parse("2000-01-01T23:30:00-08:00") == CaseClock.parse("2000-01-02T07:30:00Z"), "API timezone offsets preserve the instant")
let bytes = Data(#"{"closed":false,"missing":null,"unknown":{"value":42}}"#.utf8)
let value = try JSONDecoder().decode(JSONValue.self, from: bytes)
check(value["closed"].flag == false, "false preserved")
check(value["missing"].flag == nil, "null distinct from false")
check(value["absent"].flag == nil, "absent distinct from false")
check(try! JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(value)) == value, "unknown fields roundtrip")
let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
let bulletin = try JSONDecoder().decode(BulletinSnapshot.self, from: data)
check(bulletin.months.count == 135, "complete bundled history")
check(bulletin.uscisCharts[bulletin.latest] == nil, "missing filing chart stays unknown")
let gap = try JSONDecoder().decode(BulletinSnapshot.self, from: Data(#"{"snapshot":"test","latest":"2026-03","uscisCharts":{},"months":{"2026-01":{"employment_a":{"EB3":{"CN":"2022-01-01"}}},"2026-02":{"employment_a":{"EB3":{"CN":"C"}}},"2026-03":{"employment_a":{"EB3":{"CN":"2022-03-01"}}}}}"#.utf8))
let points = gap.history(kind: "employment", chart: "a", category: "EB3", country: "CN", through: "2026-03", limit: 12)
check(points.count == 2 && points[0].segment != points[1].segment, "history does not connect across C or missing values")
print("20 domain checks passed")

var workspace = CaseWorkspace()
let draft = workspace.draft()
check(workspace.accounts.isEmpty && workspace.records.isEmpty, "login draft does not create a saved account")
do { try workspace.confirm(draft, records: []); preconditionFailure("empty sync accepted") } catch {}
check(workspace.accounts.isEmpty, "failed sync does not persist a placeholder")
let officialRecord = CaseRecord(accountID: draft.id, payload: .object(["data": .object(["receiptNumber": .string("TST0000000001"), "formType": .string("I-765")])]), fetchedAt: Date())
try workspace.confirm(draft, records: [officialRecord])
check(workspace.accounts.count == 1 && workspace.records.count == 1, "successful official adapter records confirm an account")
let second = workspace.draft()
let secondRecord = CaseRecord(accountID: second.id, payload: officialRecord.payload, fetchedAt: Date())
try workspace.confirm(second, records: [secondRecord])
try workspace.confirm(draft, records: [officialRecord])
check(workspace.records.count == 2, "refresh preserves other account records")
let cached = try JSONEncoder().encode(workspace)
let restored = try JSONDecoder().decode(CaseWorkspace.self, from: cached)
check((try? restored.validate()) != nil, "versioned official workspace roundtrips")
var invalidCache = try JSONSerialization.jsonObject(with: cached) as! [String: Any]
invalidCache["sourceOrigin"] = "mock"
let untrusted = try JSONDecoder().decode(CaseWorkspace.self, from: JSONSerialization.data(withJSONObject: invalidCache))
check((try? untrusted.validate()) == nil, "unmarked or mock-origin caches are not admitted")
workspace.remove(draft.id)
check(workspace.accounts.count == 1 && workspace.records.first?.accountID == second.id, "account deletion remains isolated")
print("7 account workspace checks passed")

// Case fixtures are test-only, outside the native application target.
func parsedCase(_ codes: [String], current: String = "", form: String = "I-485", flags: [String: JSONValue] = [:]) -> CaseRecord {
    var data: [String: JSONValue] = [
        "receiptNumber": .string("TST0000000007"), "formType": .string(form),
        "submissionDate": .string("2026-11-02"), "updatedAtTimestamp": .string("2026-11-23T18:00:00Z"),
        "events": .array(codes.enumerated().map { index, code in .object(["eventId": .string("fixture-\(index)"), "eventCode": .string(code), "createdAtTimestamp": .string("2026-11-\(String(format: "%02d", 10 + index))T18:00:00Z"), "eventDateTime": .string("2024-01-01T00:00:00Z")]) })
    ]
    if !current.isEmpty { data["currentActionCode"] = .string(current) }
    data.merge(flags) { _, new in new }
    return CaseRecord(accountID: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, payload: .object(["data": .object(data)]), fetchedAt: Date())
}
let checksCase = parsedCase(["IAF", "FTA0", "FTA0"], current: "FTA0")
let checksInsight = CasePresentation(record: checksCase)
check(checksInsight.headline == "Database Checks Received" && checksInsight.phase == .checks, "FTA0 supplies a readable headline and Bg Checks without statusTitle")
check(checksInsight.events.count == 3 && checksInsight.events.first?.raw["eventId"].text == "fixture-2", "distinct same-code events survive and sort by createdAtTimestamp")
check(checksInsight.events.first?.timestampField == "createdAtTimestamp", "backdated eventDateTime does not replace the recorded timestamp")
check(checksInsight.filingDate == CalendarDate.parse("2026-11-02"), "date-only filing is fixed in UTC")
check(checksInsight.timeline.contains { $0.kind == .recordUpdate } && !checksInsight.timeline.contains { $0.kind == .observedSilentUpdate }, "one snapshot's newer updatedAt is a record update, not a fabricated observed silent touch")
let approvedInsight = CasePresentation(record: parsedCase(["IAF", "H008"], current: "H008", flags: ["closed": .bool(false), "areAllGroupStatusesComplete": .bool(false)]))
check(approvedInsight.phase == .decision && approvedInsight.headline == "Case Approved", "H008 approval is not hidden by lagging closed/group flags")
check(CasePresentation(record: parsedCase(["LDA"], form: "I-765")).headline.contains("EAD Card"), "card production uses I-765 EAD wording")
check(CasePresentation(record: parsedCase(["LEA"], form: "I-131")).headline.contains("Travel Document"), "I-131 uses travel document wording")
check(CasePresentation(record: parsedCase(["SA"])).phase == .decision, "form-specific SA approval is decoded")
check(CasePresentation(record: parsedCase(["FTA0", "FJ"])).phase == .interview, "scheduled interview stays an interview stage")
check(CasePresentation(record: parsedCase(["FJ", "HG"])).phase == .postInterview, "conducted interview advances to post-interview")
check(CasePresentation(record: parsedCase(["FTA1"])).phase == .checks, "FTA1 without interview evidence does not fabricate interview waiver")
let rfeInsight = CasePresentation(record: parsedCase(["FTA0", "IKA"]))
check(rfeInsight.pendingEvidence && rfeInsight.symbol == "exclamationmark.triangle.fill" && rfeInsight.tone == .amber, "active RFE overrides the card with amber attention")
check(!CasePresentation(record: parsedCase(["IK", "HA"])).pendingEvidence, "later recorded RFE response clears the historical request alert")
check(CasePresentation(record: parsedCase(["FTA0", "II"])).phase != .decision, "intent to deny is not a final denial")
check(CasePresentation(record: parsedCase(["EA"])).stageTitle == "Decision · Denied", "final denial code is separate from NOID")
check(checksInsight.flags.first { $0.id == "closed" }?.text == "Not provided", "missing closed flag remains unknown")
check(CasePresentation(record: parsedCase(["IAF"], flags: ["actionRequired": .bool(false)])).flags.first { $0.id == "actionRequired" }?.text == "No action required", "explicit false differs from missing")
let unknownInsight = CasePresentation(record: parsedCase(["ZZ_UNKNOWN"]))
check(unknownInsight.events.first?.meaning.category == .unknown && unknownInsight.headline.contains("ZZ_UNKNOWN"), "unknown codes remain visible and neutral")
var portalRecord = checksCase
portalRecord.portalStatus = PortalStatus(text: "Case Is Being Actively Reviewed", sourceURL: "https://my.uscis.gov/account/applicant", capturedAt: Date())
check(CasePresentation(record: portalRecord).headline == "Case Is Being Actively Reviewed", "captured official portal headline takes precedence")
var touchesWorkspace = CaseWorkspace()
let touchAccount = touchesWorkspace.draft()
var beforeTouch = checksCase; beforeTouch.accountID = touchAccount.id
try touchesWorkspace.confirm(touchAccount, records: [beforeTouch])
var afterTouch = beforeTouch
if case .object(var envelope) = afterTouch.payload, case .object(var d) = envelope["data"] {
    d["updatedAtTimestamp"] = .string("2026-12-01T18:00:00Z"); envelope["data"] = .object(d); afterTouch.payload = .object(envelope)
}
try touchesWorkspace.confirm(touchAccount, records: [afterTouch])
try touchesWorkspace.confirm(touchAccount, records: [afterTouch])
check(touchesWorkspace.records.first?.silentUpdates?.count == 1, "snapshot-comparison silent update is preserved and deduplicated")
check(!jsonForTest(touchesWorkspace.records[0].payload).contains("SILENT-UPDATE"), "app-generated touch never modifies original API JSON")
func jsonForTest(_ value: JSONValue) -> String { String(data: try! JSONEncoder().encode(value), encoding: .utf8)! }

func page(_ origin: String, path: String = "/", blocked: Bool = false, signedIn: Bool = false, link: String? = nil, cases: String? = nil, receipts: Int = 0) -> PortalSnapshot {
    PortalSnapshot(origin: origin, path: path, blocked: blocked, signedIn: signedIn, portalHref: link, casesHref: cases, receipts: receipts)
}
check(PortalFlow.next(page("https://myaccount.uscis.gov", path: "/sign-in", link: "https://my.uscis.gov/")) == .waitForSignIn, "sign-in page cannot be advanced before authentication")
check(PortalFlow.next(page("https://myaccount.uscis.gov", blocked: true, signedIn: true, link: "https://my.uscis.gov/")) == .waitForSignIn, "MFA or verification input blocks automatic navigation")
for path in ["/auth", "/auth/", "/auth/verify", "/AUTH", "/%61uth", "/mfa", "/authentication", "/two-factor"] {
    check(PortalFlow.next(page("https://myaccount.uscis.gov", path: path, signedIn: true, link: "https://my.uscis.gov/")) == .waitForSignIn, "MFA route \(path) waits even with signed-in markers and a portal link")
}
check(!PortalFlow.canAdvance(from: URL(string: "https://myaccount.uscis.gov/auth")), "a stale dashboard probe cannot advance a live MFA page")
check(PortalFlow.next(page("https://myaccount.uscis.gov", path: "/account", signedIn: true, link: "https://myaccount.uscis.gov/sso/myuscis")) == .navigate(URL(string: "https://myaccount.uscis.gov/sso/myuscis")!), "after MFA returns to the dashboard, observed SSO routing resumes")
check(PortalFlow.next(page("https://my.uscis.gov", path: "/auth", receipts: 5)) == .waitForSignIn, "receipt text never starts synchronization on an MFA route")
check(PortalFlow.next(page("https://myaccount.uscis.gov", signedIn: true)) == .navigate(PortalFlow.portal), "signed-in dashboard automatically enters My USCIS")
check(PortalFlow.next(page("https://myaccount.uscis.gov", link: "https://myaccount.uscis.gov/sso/myuscis")) == .navigate(URL(string: "https://myaccount.uscis.gov/sso/myuscis")!), "observed official SSO link is followed in the same session")
check(PortalFlow.next(page("https://my.uscis.gov", receipts: 5)) == .synchronize, "loaded case list triggers automatic data sync")
check(PortalFlow.next(page("https://my.uscis.gov", cases: "https://my.uscis.gov/account/applicant")) == .navigate(URL(string: "https://my.uscis.gov/account/applicant")!), "observed case-list route is opened automatically")
check(PortalFlow.signIn.absoluteString == "https://myaccount.uscis.gov/sign-in", "login starts at the official sign-in route")
check(PortalFlow.next(page("https://my.uscis.gov")) == .navigate(URL(string: "https://my.uscis.gov/account/applicant")!), "post-MFA portal root advances to applicant without requiring a rendered link")
check(PortalFlow.next(page("https://my.uscis.gov", blocked: true)) == .waitForSignIn, "verification on the portal root still blocks the applicant redirect")
check(PortalFlow.next(page("https://my.uscis.gov", path: "/account/applicant", cases: "https://my.uscis.gov/account/applicant")) == .waitForCases, "applicant self-link cannot cause reloads while cases render")
check(!PortalFlow.canAdvance(from: URL(string: "https://my.uscis.gov/account/applicant"), matching: page("https://my.uscis.gov")), "stale root probe cannot reload the applicant page after navigation")
check(PortalFlow.canAdvance(from: URL(string: "https://my.uscis.gov/"), matching: page("https://my.uscis.gov")), "matching completed root probe can enter applicant")
check(PortalFlow.next(page("https://example.com", receipts: 5)) == .waitForSignIn, "receipt-like content on an external origin is never read")
check(PortalFlow.allowed("https://my.uscis.gov.evil.example/") == nil && PortalFlow.allowed("http://my.uscis.gov/") == nil, "lookalike hosts and HTTP routes are rejected")
check(PortalFlow.allowed("https://user:password@my.uscis.gov/") == nil, "credential-bearing route URLs are rejected")
check(CasePresentation(record: parsedCase(["H008", "FTA0"], current: "FTA0")).headline == "Case Approved", "a later background-check record does not hide an observed approval event")
touchesWorkspace.togglePin(touchesWorkspace.records[0].id)
try touchesWorkspace.confirm(touchAccount, records: [afterTouch])
check(touchesWorkspace.records[0].isPinned == true, "pin preference survives official-case refresh")
check(checksInsight.elapsedDays(now: CaseClock.parse("2026-12-03T06:40:00Z")!, todayTimeZone: TimeZone(identifier: "America/Los_Angeles")!) == 30, "calendar-day count uses today's local date without shifting fixed filing date")
let invalidPreferredTimestamp: JSONValue = .object(["createdAtTimestamp": .string("bad timestamp"), "eventTimestamp": .string("2026-11-23T18:00:00Z")])
check(CaseClock.event(invalidPreferredTimestamp).0 == "eventTimestamp", "invalid preferred timestamp falls back to a valid recorded timestamp")
print("Case interpretation and portal routing regression checks passed")

let orderingRecords = [parsedCase(["FTA0"]), parsedCase(["SA"]), parsedCase(["IAF"])]
check(CaseOrdering.sorted(orderingRecords, by: .stageForward).map { CasePresentation(record: $0).phase } == [.filed, .checks, .decision], "stage sort follows recorded phases")
check(CaseOrdering.sorted(orderingRecords, by: .stageReverse).map { CasePresentation(record: $0).phase } == [.decision, .checks, .filed], "reverse stage sort")
var undated = parsedCase(["IAF"]); undated.payload = .object(["data": .object(["receiptNumber": .string("UNKNOWN-DATE"), "events": .array([])])])
check(CaseOrdering.sorted([undated, orderingRecords[0]], by: .receiptOldest).last?.receipt == "UNKNOWN-DATE", "unknown receipt dates sort last")
var publicationSnapshot = bulletin; publicationSnapshot.publicationDates = ["2026-12": "2026-11-05"]
check(try! JSONDecoder().decode(BulletinSnapshot.self, from: JSONEncoder().encode(publicationSnapshot)).publicationDates?["2026-12"] == "2026-11-05", "optional source publication dates roundtrip")
check(bulletin.publicationDates == nil, "missing publication dates are never inferred from snapshot dates")

// Current-month date conditions, including unknown rules and strict equality.
let priorityDate = "2022-06-15"
check(PriorityAssessment(pd: priorityDate, a: "2022-01-01", b: "2022-06-01", filingChart: "dates_for_filing").state == .waiting, "neither cutoff current waits")
check(PriorityAssessment(pd: priorityDate, a: "2022-01-01", b: "2023-01-01", filingChart: "dates_for_filing").state == .filingOpen, "B current and selected by USCIS permits filing condition")
check(PriorityAssessment(pd: priorityDate, a: "2022-01-01", b: "2023-01-01", filingChart: "final_action").state == .filingClosed, "B current but not accepted cannot authorize filing")
check(PriorityAssessment(pd: priorityDate, a: "2023-01-01", b: "2023-06-01", filingChart: "dates_for_filing").state == .ready, "A and B current allow final-action condition")
check(PriorityAssessment(pd: priorityDate, a: "2022-01-01", b: "2023-01-01", filingChart: nil).state == .unconfirmed, "missing USCIS chart never becomes closed or open")
check(PriorityAssessment(pd: priorityDate, a: priorityDate, b: priorityDate, filingChart: "dates_for_filing").state == .waiting, "cutoff equality does not qualify on either table")
check(PriorityAssessment(pd: priorityDate, a: "U", b: nil, filingChart: nil).state == .unavailable, "unavailable and missing cutoffs are explicit")
check(CalendarDate.today(in: TimeZone(identifier: "America/Los_Angeles")!, now: CaseClock.parse("2026-12-04T02:00:00Z")!) == "2026-12-03", "day counts use selected timezone across UTC boundary")
var upcoming = bulletin; upcoming.latest = "2027-01"
check(upcoming.currentMonth(now: CaseClock.parse("2026-12-03T20:00:00Z")!) == "2026-12", "upcoming bulletin never changes effective current month")
func sortable(_ receipt: String, _ updated: String?) -> CaseRecord {
    var data: [String: JSONValue] = ["receiptNumber": .string(receipt), "formType": .string("I-765"), "submissionDate": .string("2026-11-02")]
    if let updated { data["updatedAtTimestamp"] = .string(updated) }
    return CaseRecord(accountID: UUID(), payload: .object(["data": .object(data)]), fetchedAt: Date())
}
let updateRecords = [sortable("TST0000000001", "2026-11-23T23:00:00Z"), sortable("TST0000000002", "2026-12-01T01:00:00Z"), sortable("TST0000000003", nil)]
check(CaseOrdering.sorted(updateRecords, by: .updateNewest).map(\.receipt) == ["TST0000000002", "TST0000000001", "TST0000000003"], "last-update descending sorts by instant and keeps unknown last")
check(CaseOrdering.sorted(updateRecords, by: .updateOldest).map(\.receipt) == ["TST0000000001", "TST0000000002", "TST0000000003"], "last-update ascending keeps unknown last")
check(CaseSort.receiptNewest.selecting(.receipt) == .receiptOldest && CaseSort.updateOldest.selecting(.receipt) == .receiptNewest, "selected sort toggles while a new date field starts newest first")

func officialTable(_ kind: String, _ chart: String, _ value: String) -> String {
    let categories = kind == "Family-Sponsored" ? ["F1", "F2A", "F2B", "F3", "F4"] : ["1st", "2nd", "3rd", "4th", "Other Workers", "5th Unreserved"]
    return "<h2>\(chart). \(chart == "A" ? "FINAL ACTION DATES" : "DATES FOR FILING")</h2><table><tr>" + [kind, "All Chargeability Areas Except Those Listed", "CHINA-mainland born", "INDIA", "MEXICO", "PHILIPPINES"].map { "<th>\($0)</th>" }.joined() + "</tr>" + categories.map { "<tr><td>\($0)</td>" + Array(repeating: "<td>\(value)</td>", count: 5).joined() + "</tr>" }.joined() + "</table>"
}
let officialHTML = "<h1>Visa Bulletin For December 2026</h1>" + officialTable("Family-Sponsored", "A", "01JAN22") + officialTable("Family-Sponsored", "B", "C") + officialTable("Employment-Based", "A", "22JAN22") + officialTable("Employment-Based", "B", "01DEC23")
let parsedOfficial = try! OfficialBulletinParser.parse(officialHTML, month: "2026-12")
check(parsedOfficial.tables["employment_a"]?["EB3"]?["CN"] == "2022-01-22" && parsedOfficial.tables["family_b"]?["F2A"]?["ROW"] == "C", "official HTML preserves the four chart identities and values")
check(OfficialBulletinParser.cutoff("31FEB26") == nil && OfficialBulletinParser.cutoff("U") == "U", "invalid official calendar values are rejected while U stays distinct")
check((try? OfficialBulletinParser.parse(officialHTML, month: "2027-01")) == nil, "a page for another month cannot overwrite requested dates")
check((try? OfficialBulletinParser.parse(officialHTML.replacingOccurrences(of: "22JAN22", with: "unknown"), month: "2026-12")) == nil, "an unknown cell invalidates the entire official month")
let observedLinks = try! OfficialBulletinParser.links("<a href='/content/travel/en/legal/visa-law0/visa-bulletin/2027/visa-bulletin-for-december-2026.html'>Current</a><a href='https://evil.example/content/travel/en/legal/visa-law0/visa-bulletin/2027/visa-bulletin-for-january-2027.html'>Ignore</a>")
check(observedLinks.count == 1 && observedLinks[0].month == "2026-12", "official refresh follows only observed allowlisted links")
check(OfficialBulletinParser.publicationDate("<meta name='last-modified' content='2026-11-22'>") == nil, "last-modified is not an official publication date")
check(OfficialBulletinParser.publicationDate("{\"datePublished\":\"2026-11-22T10:00:00Z\"}") == "2026-11-22", "explicit datePublished metadata is accepted")
check(OfficialBulletinParser.rules("<p>For all employment-based preference categories, you must use the Dates for Filing chart in the Department of State Visa Bulletin for December 2026.</p>")["2026-12"]?["employment"] == "dates_for_filing", "USCIS affirmative month-specific rule is parsed")
check(OfficialBulletinParser.rules("<a>Dates for Filing December 2026</a>").isEmpty, "a filing-chart link does not establish a USCIS rule")
check(OfficialBulletinParser.access("<title>Attention Required! | Cloudflare</title><h1>Sorry, you have been blocked</h1>") == .blocked, "Cloudflare block page is terminal, not an endless verification spinner")
check(OfficialBulletinParser.access("<h1>Just a moment…</h1><p>Verifying you are human</p>") == .verification, "challenge detection includes active verification and Unicode ellipsis")
check(OfficialBulletinParser.access(officialHTML + "<script src='/cdn-cgi/challenge-platform/scripts/jsd/main.js'></script>") == .content, "passive Cloudflare scripts do not misclassify a valid bulletin")
check(OfficialBulletinParser.allowsNavigation(URL(string: "about:srcdoc")!, mainFrame: false) && OfficialBulletinParser.allowsNavigation(URL(string: "https://challenges.cloudflare.com/turnstile/")!, mainFrame: false), "challenge frames may use srcdoc and the Cloudflare origin")
check(!OfficialBulletinParser.allowsNavigation(URL(string: "https://challenges.cloudflare.com/")!, mainFrame: true) && !OfficialBulletinParser.allowsNavigation(URL(string: "file:///etc/passwd")!, mainFrame: false), "public reader keeps main navigation official and blocks local file frames")

check(WidgetCalendar.elapsed("2026-11-02", now: CaseClock.parse("2026-12-04T02:00:00Z")!, timeZone: "America/Los_Angeles") == 31, "widget elapsed days use the chosen calendar day")
check(WidgetCalendar.day("2026-02-30") == nil, "widget date math rejects normalized invalid days")
let widgetRecord = WidgetCase(id: "local-id", accountID: "account-id", form: "I-765", receipt: "TST0000000001", applicant: "Applicant", status: "Received", received: "2026-11-02", updated: nil, tone: "blue")
let widgetSaved = WidgetSnapshot(checkedAt: nil, cases: [widgetRecord], accounts: [], hideReceipt: true, language: "en", timeZone: "UTC")
let widgetEncoded = try! JSONEncoder().encode(widgetSaved)
check(try! JSONDecoder().decode(WidgetSnapshot.self, from: widgetEncoded).cases[0].form == "I-765", "minimal widget snapshot roundtrips")
let widgetText = String(data: widgetEncoded, encoding: .utf8)!
check(!widgetText.contains("formName") && !widgetText.contains("payload") && !widgetText.contains("cookie") && !widgetText.contains("token"), "widget contract excludes application names, raw payload and credentials")

let freshCheck = Date(timeIntervalSince1970: 1000)
check(!BulletinFreshness.shouldRefresh(checkedAt: freshCheck, now: freshCheck.addingTimeInterval(299)), "a persisted recent check skips network work across launches")
check(BulletinFreshness.shouldRefresh(checkedAt: freshCheck, now: freshCheck.addingTimeInterval(300)), "network validation resumes after the five-minute window")
check(BulletinFreshness.shouldRefresh(checkedAt: freshCheck, now: freshCheck, force: true), "manual refresh bypasses the persisted interval")
check(CalendarDate.days(from: "2026-11-27", to: "2026-12-03") == 6, "publication age uses calendar dates rather than elapsed hours")

// Status endpoint fixtures are synthetic and never bundled with the app.
let officialStatusPayload = try JSONDecoder().decode(JSONValue.self, from: Data(#"{"data":{"receiptNumber":"TST0000000007","statusTitle":"USCIS Is currently Processing the Case","statusText":"USCIS is processing your case. <a href=\"https://www.uscis.gov/addresschange\" target=\"_blank\">Address &amp; contact</a>","jurisdiction":"NSC","jurisdictionDescription":"NEBRASKA SERVICE CENTER"}}"#.utf8))
var statusRecord = checksCase
statusRecord.officialStatus = OfficialCaseStatus(payload: officialStatusPayload, fetchedAt: CalendarDate.parse("2026-12-04")!)
let statusInsight = CasePresentation(record: statusRecord)
check(statusInsight.officialHeadline == "USCIS Is currently Processing the Case", "official status endpoint headline precedes the interpreted event headline")
check(statusInsight.officialDescription == "USCIS is processing your case. Address & contact", "official description renders HTML anchors as inert readable text")
check(statusRecord.officialStatus?.jurisdiction == "NSC" && statusRecord.officialStatus?.jurisdictionDescription == "NEBRASKA SERVICE CENTER", "jurisdiction code and description remain separate official fields")
check(CaseStatusText.plain("<script>bad()</script><p>A &#38; B</p>C<br>D") == "A & B\nC\nD", "status text removes executable content and decodes numeric entities")
var statusWorkspace = CaseWorkspace(); let statusAccount = statusWorkspace.draft(); statusRecord.accountID = statusAccount.id
try statusWorkspace.confirm(statusAccount, records: [statusRecord]); statusWorkspace.suspendSession(statusAccount.id)
let blockedWorkspace = try JSONDecoder().decode(CaseWorkspace.self, from: JSONEncoder().encode(statusWorkspace))
check(blockedWorkspace.sessionAccess?.canRead(statusAccount.id) == false, "expired-account suspension survives a relaunch")
check(blockedWorkspace.sessionAccess?.canRead(UUID()) == true, "one expired account does not block other account sessions")
var resumedWorkspace = blockedWorkspace; var statusUnavailable = statusRecord; statusUnavailable.officialStatus = nil
try resumedWorkspace.confirm(statusAccount, records: [statusUnavailable])
check(resumedWorkspace.sessionAccess?.canRead(statusAccount.id) == true, "successful authenticated sync clears the persisted suspension")
check(resumedWorkspace.records.first?.officialStatus?.jurisdiction == "NSC", "optional endpoint failure preserves the last successful status with its original capture time")
var statusMissingOffice = statusRecord
statusMissingOffice.officialStatus = OfficialCaseStatus(payload: .object(["data":.object(["receiptNumber":.string(statusRecord.receipt),"statusTitle":.string("Processing")])]), fetchedAt: Date())
try resumedWorkspace.confirm(statusAccount, records: [statusMissingOffice])
check(resumedWorkspace.records.first?.officialStatus?.jurisdiction == "", "a successful status response omitting office fields does not invent a current jurisdiction")

check(WidgetLayoutSize.small.modes == [.elapsed, .countdown], "2x2 widgets offer only filing days and countdown")
check(WidgetLayoutSize.medium.modes == [.elapsed, .countdown, .status], "2x4 widgets add status without description")
check(WidgetLayoutSize.large.modes == [.statusWithDescription, .all] && WidgetLayoutSize.extraLarge.modes == [.all], "4x4 and 4x6 widgets expose only the requested modes")
check(WidgetLayoutSize.large.caseLimit == 3 && WidgetLayoutSize.extraLarge.caseLimit == 4, "all-case widgets cap their visible rows at three and four")
check(WidgetCalendar.target("2026-11-02", days: 180) == WidgetCalendar.day("2027-05-01"), "countdown footer shows the actual calendar target date")
let richWidgetRecord = WidgetCase(id: "local-id", accountID: "account-id", form: "I-765", receipt: "TST0000000001", applicant: "Applicant", status: "Processing", received: "2026-11-02", updated: nil, tone: "blue", phase: 1, symbol: "checkmark.shield.fill", officialDescription: "Official description")
let restoredRichWidget = try JSONDecoder().decode(WidgetCase.self, from: JSONEncoder().encode(richWidgetRecord))
check(restoredRichWidget.phase == 1 && restoredRichWidget.officialDescription == "Official description", "sanitized widget data carries the same stage and official description as case detail")
check(try! JSONDecoder().decode(WidgetCase.self, from: JSONEncoder().encode(widgetRecord)).phase == nil, "pre-update widget caches remain readable without inventing missing progress")

check(PortalFlow.recoveryURL(current: nil, isLoading: false, verification: false) == PortalFlow.portal, "a reconstructed browser restores the protected portal before demanding credentials")
for path in ["/sign-in", "/auth", "/auth/verify", "/mfa", "/account"] {
    let current = URL(string: "https://myaccount.uscis.gov" + path)!
    check(PortalFlow.recoveryURL(current: current, isLoading: false, verification: false) == nil, "reopening login preserves existing identity-provider state at " + path)
}
check(PortalFlow.recoveryURL(current: PortalFlow.portal, isLoading: true, verification: false) == nil, "SSO in flight is not restarted by opening the sheet")
let challengeURL = URL(string: "https://my.uscis.gov/account/applicant?verification=pending")!
check(PortalFlow.recoveryURL(current: challengeURL, isLoading: false, verification: true) == challengeURL, "interactive verification stays in the original account page")
check(PortalFlow.recoveryURL(current: URL(string: "https://untrusted.example/auth"), isLoading: false, verification: true) == PortalFlow.portal, "browser recovery never resumes an untrusted origin")
