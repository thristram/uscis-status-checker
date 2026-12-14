import Foundation

enum CaseTone: String, Sendable { case blue, purple, amber, green, red, gray }
enum CasePhase: Int, CaseIterable, Sendable {
    case filed, checks, interview, postInterview, decision
    var title: String { ["Filed", "Bg Checks", "Interview", "Post-Interview", "Decision"][rawValue] }
    var shortTitle: String { ["Filed", "Checks", "Interview", "Review", "Decision"][rawValue] }
}
struct PortalStatus: Codable, Sendable { var text: String; var sourceURL: String; var capturedAt: Date }
struct CaseTouch: Codable, Sendable { var timestamp: String; var observedAt: Date }
struct CaseFlag: Identifiable, Sendable { var id: String; var title: String; var text: String; var tone: CaseTone }
struct CaseTimelineEntry: Identifiable, Sendable {
    enum Kind: Equatable, Sendable { case event, submission, recordUpdate, observedSilentUpdate }
    var id: String
    var kind: Kind
    var code: String
    var meaning: EventMeaning
    var date: Date?
    var timestamp: String
    var timestampField: String
    var raw: JSONValue
    var categoryLabel: String {
        switch kind {
        case .submission: "Filing"
        case .recordUpdate: "Record update"
        case .observedSilentUpdate: "Silent update"
        case .event: CasePresentation.categoryLabel(meaning.category)
        }
    }
    var tone: CaseTone { kind == .observedSilentUpdate || kind == .recordUpdate ? .purple : CasePresentation.tone(meaning.category) }
}

enum CaseClock {
    private static let fractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    private static let seconds = Date.ISO8601FormatStyle()
    static func parse(_ value: String) -> Date? {
        if value.utf8.count == 10 { return CalendarDate.parse(value) }
        return (try? fractional.parse(value)) ?? (try? seconds.parse(value))
    }
    static func first(_ record: JSONValue, _ keys: [String]) -> (String, String) {
        var firstNonempty = ("", "")
        for key in keys {
            let value = record[key].text
            if value.isEmpty { continue }
            if firstNonempty.0.isEmpty { firstNonempty = (key, value) }
            if parse(value) != nil { return (key, value) }
        }
        return firstNonempty
    }
    static func event(_ value: JSONValue) -> (String, String) { first(value, ["createdAtTimestamp", "createdAt", "eventTimestamp", "eventDateTime"]) }
}

struct CasePresentation: Sendable {
    let record: CaseRecord
    let events: [CaseTimelineEntry]
    let filing: (String, String)
    let updated: (String, String)
    let filingDate: Date?
    let updatedDate: Date?
    var data: JSONValue { record.data }
    var rawEvents: [JSONValue] { data["events"].items }
    init(record: CaseRecord) {
        self.record = record
        let data = record.data
        filing = CaseClock.first(data, ["submissionTimestamp", "submissionDate"])
        updated = CaseClock.first(data, ["updatedAtTimestamp", "updatedAt"])
        filingDate = CaseClock.parse(filing.1)
        updatedDate = CaseClock.parse(updated.1)
        // Decode and sort once per immutable record presentation, not per label.
        events = data["events"].items.enumerated().map { index, event in
            let clock = CaseClock.event(event), code = event["eventCode"].text
            return CaseTimelineEntry(id: "event-\(index)-\(event["eventId"].text)", kind: .event, code: code, meaning: USCISCodebook.meaning(code, form: record.form, formName: data["formName"].text), date: CaseClock.parse(clock.1), timestamp: clock.1, timestampField: clock.0, raw: event)
        }.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
    }
    var currentCode: String { let current = data["currentActionCode"].text; return current.isEmpty ? events.first?.code ?? "" : current }
    var currentMeaning: EventMeaning { USCISCodebook.meaning(currentCode, form: record.form, formName: data["formName"].text) }
    var officialHeadline: String? {
        if let status = record.officialStatus, !status.title.isEmpty { return status.title }
        if let portal = record.portalStatus, URL(string: portal.sourceURL)?.host == "my.uscis.gov", !portal.text.isEmpty { return portal.text }
        let value = data["statusTitle"].text; return value.isEmpty ? nil : value
    }
    var officialDescription: String? { record.officialStatus.flatMap { $0.description.isEmpty ? nil : $0.description } }
    private var codes: Set<String> { Set(rawEvents.map { $0["eventCode"].text } + [currentCode]) }
    private var decision: EventCategory? {
        let official = officialHeadline?.lowercased() ?? ""
        if official.contains("case was denied") || official == "case denied" { return .denied }
        if official.contains("case was approved") || official == "case approved" { return .approved }
        let candidates = events.filter { [.approved, .card].contains($0.meaning.category) || ["EA", "IFA"].contains($0.code) }
        if [.approved, .card].contains(currentMeaning.category) { return currentMeaning.category }
        if ["EA", "IFA"].contains(currentCode) { return .denied }
        return candidates.first?.meaning.category
    }
    var pendingEvidence: Bool {
        guard decision == nil else { return false }
        let issued = events.first { ["FBA", "FBB", "IK", "IKA", "FE", "II"].contains($0.code) }
        let received = events.first { $0.code == "HA" }
        if ["FBA", "FBB", "IK", "IKA", "FE", "II"].contains(currentCode) { return true }
        guard let issued else { return false }
        guard let received else { return true }
        return (issued.date ?? .distantPast) > (received.date ?? .distantPast)
    }
    var needsAttention: Bool { data["actionRequired"].flag == true || pendingEvidence }
    var phase: CasePhase {
        if decision != nil { return .decision }
        if codes.contains("HG") || (codes.contains("FTA1") && codes.contains("FJ")) { return .postInterview }
        if rawEvents.contains(where: { USCISCodebook.entries[$0["eventCode"].text]?.category == .interview }) || currentMeaning.category == .interview { return .interview }
        if rawEvents.contains(where: { USCISCodebook.entries[$0["eventCode"].text]?.category == .checks }) || currentMeaning.category == .checks { return .checks }
        return .filed
    }
    var tone: CaseTone {
        if needsAttention { return .amber }
        if let decision { return Self.tone(decision) }
        if currentMeaning.category == .hold { return .amber }
        return phase == .checks ? .purple : phase == .interview ? .amber : .blue
    }
    var symbol: String {
        if needsAttention { return "exclamationmark.triangle.fill" }
        if decision == .denied { return "xmark.seal.fill" }
        if decision != nil { return "checkmark.seal.fill" }
        switch phase { case .filed: return "doc.text.fill"; case .checks: return "checkmark.shield.fill"; case .interview: return "person.2.fill"; case .postInterview: return "doc.text.magnifyingglass"; case .decision: return "checkmark.seal.fill" }
    }
    var stageTitle: String { needsAttention ? "Attention needed" : decision == .denied ? "Decision · Denied" : decision != nil ? "Decision · Approved" : phase.title }
    private var headlineEvent: CaseTimelineEntry? {
        if decision != nil { return events.first { [.approved, .card].contains($0.meaning.category) || ["EA", "IFA"].contains($0.code) } }
        if pendingEvidence { return events.first { ["FBA", "FBB", "IK", "IKA", "FE", "II"].contains($0.code) } }
        return nil
    }
    var headlineCode: String {
        if decision != nil, ([EventCategory.approved, .card].contains(currentMeaning.category) || ["EA", "IFA"].contains(currentCode)), !events.contains(where: { $0.code == currentCode }) { return currentCode }
        return headlineEvent?.code ?? currentCode
    }
    var headline: String {
        if let officialHeadline { return officialHeadline }
        if !headlineCode.isEmpty { return USCISCodebook.meaning(headlineCode, form: record.form, formName: data["formName"].text).title }
        if let event = events.first { return event.meaning.title }
        return filingDate != nil ? "Application filed" : "No status event recorded"
    }
    var summary: String {
        if let decision { return decision == .denied ? "A denial event is recorded. Review the official decision and notices in your USCIS account." : "Approval or document-production activity is recorded. The case record can remain open after approval; check the official portal for its current status." }
        if pendingEvidence { return "An evidence request or intent-to-deny event needs attention. Review the official notice for the required response and deadline." }
        if currentMeaning.category == .hold { return "A hold-related record is present. The original event and status flags are shown below." }
        if phase == .postInterview { return "Post-interview activity is recorded. These events do not establish a decision date." }
        return currentCode.isEmpty ? "Your recorded USCIS activity is shown in the timeline." : currentMeaning.detail
    }
    func elapsedDays(now: Date = Date(), todayTimeZone: TimeZone = .current) -> Int? {
        guard let filingDate else { return nil }
        let end = decision != nil || data["closed"].flag == true ? updatedDate ?? now : now
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(secondsFromGMT: 0)!
        var local = utc; local.timeZone = todayTimeZone
        guard let endDay = utc.date(from: local.dateComponents([.year, .month, .day], from: end)) else { return nil }
        return max(0, utc.dateComponents([.day], from: utc.startOfDay(for: filingDate), to: endDay).day ?? 0)
    }
    var timeline: [CaseTimelineEntry] {
        var rows = events
        if !filing.1.isEmpty {
            rows.append(CaseTimelineEntry(id: "submission", kind: .submission, code: "SUBMIT", meaning: EventMeaning(title: "Application filed", detail: "The submission date is shown in UTC so the receipt date stays the same in every time zone.", category: .receipt), date: filingDate, timestamp: filing.1, timestampField: filing.0, raw: .null))
        }
        for touch in record.silentUpdates ?? [] {
            rows.append(CaseTimelineEntry(id: "silent-" + touch.timestamp, kind: .observedSilentUpdate, code: "SILENT-UPDATE", meaning: EventMeaning(title: "Silent case update", detail: "The case update timestamp changed between successful syncs without a new visible event. This is an app observation, not a USCIS event code or proof of officer review.", category: .unknown), date: CaseClock.parse(touch.timestamp), timestamp: touch.timestamp, timestampField: "updatedAtTimestamp · snapshot comparison", raw: .null))
        }
        if let date = updatedDate, date > (events.compactMap(\.date).max() ?? filingDate ?? .distantPast), !(record.silentUpdates ?? []).contains(where: { CaseClock.parse($0.timestamp) == date }) {
            rows.append(CaseTimelineEntry(id: "record-update-" + updated.1, kind: .recordUpdate, code: "RECORD-UPDATE", meaning: EventMeaning(title: "Case record updated", detail: "The record update time is later than the latest visible event. No new USCIS event is asserted from this timestamp alone.", category: .unknown), date: date, timestamp: updated.1, timestampField: updated.0, raw: .null))
        }
        return rows.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
    }
    var notices: [JSONValue] { data["notices"].items.sorted { (CaseClock.parse($0["generationDate"].text) ?? .distantPast) > (CaseClock.parse($1["generationDate"].text) ?? .distantPast) } }
    var flags: [CaseFlag] {
        func flag(_ key: String, _ title: String, _ yes: String, _ no: String, _ yesTone: CaseTone, _ noTone: CaseTone = .gray) -> CaseFlag {
            let value = data[key].flag
            return CaseFlag(id: key, title: title, text: value.map { $0 ? yes : no } ?? "Not provided", tone: value.map { $0 ? yesTone : noTone } ?? .gray)
        }
        return [
            flag("closed", "Case record", "Closed", "Open", .gray, .green),
            flag("ackedByAdjudicatorAndCms", "Adjudicator status", "Adjudicator & CMS acknowledged", "Pending", .amber),
            flag("isPremiumProcessed", "Processing type", "Premium processing", "Standard processing", .purple),
            flag("areAllGroupStatusesComplete", "Group status", "All complete", "Pending", .green, .amber),
            flag("actionRequired", "Action required", "Action required", "No action required", .amber, .green),
            CaseFlag(id: "evidenceRequests", title: "Evidence requests", text: pendingEvidence ? "Response may be required" : data["evidenceRequests"] == .null ? "Not provided" : data["evidenceRequests"].items.isEmpty ? "None listed" : "\(data["evidenceRequests"].items.count) records", tone: pendingEvidence ? .amber : .gray),
        ]
    }
    static func categoryLabel(_ category: EventCategory) -> String {
        switch category { case .receipt: "Receipt"; case .checks: "Bg Checks"; case .interview: "Interview"; case .processing: "Processing"; case .hold: "Hold"; case .approved: "Approved"; case .card: "Card / document"; case .rfe: "RFE"; case .denied: "Adverse action"; case .closed: "Closed"; case .unknown: "Event" }
    }
    static func tone(_ category: EventCategory) -> CaseTone {
        switch category { case .checks: .purple; case .interview, .hold, .rfe: .amber; case .approved, .card: .green; case .denied: .red; case .closed, .unknown: .gray; default: .blue }
    }
}
