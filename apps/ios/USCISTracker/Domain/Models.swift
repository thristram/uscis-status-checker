import Foundation

// Preserve unknown API fields and nulls. No status is inferred from missing flags.
public enum JSONValue: Codable, Sendable, Equatable {
    case string(String), number(Double), bool(Bool), object([String: JSONValue]), array([JSONValue]), null
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let v = try? c.decode(Bool.self) { self = .bool(v) }
        else if let v = try? c.decode(String.self) { self = .string(v) }
        else if let v = try? c.decode(Double.self) { self = .number(v) }
        else if let v = try? c.decode([String: JSONValue].self) { self = .object(v) }
        else { self = .array(try c.decode([JSONValue].self)) }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self { case .string(let v): try c.encode(v); case .number(let v): try c.encode(v); case .bool(let v): try c.encode(v); case .object(let v): try c.encode(v); case .array(let v): try c.encode(v); case .null: try c.encodeNil() }
    }
    public subscript(_ key: String) -> JSONValue { if case .object(let v) = self { return v[key] ?? .null }; return .null }
    public var text: String { if case .string(let v) = self { return v }; return "" }
    public var items: [JSONValue] { if case .array(let v) = self { return v }; return [] }
    public var flag: Bool? { if case .bool(let v) = self { return v }; return nil }
}
public struct Account: Identifiable, Codable, Equatable, Sendable { public var id: UUID; public var name: String }
public struct CaseRecord: Identifiable, Codable, Sendable {
    public var accountID: UUID
    public var payload: JSONValue
    public var fetchedAt: Date
    var portalStatus: PortalStatus? = nil
    var officialStatus: OfficialCaseStatus? = nil
    var silentUpdates: [CaseTouch]? = nil
    var isPinned: Bool? = nil
    public var id: String { accountID.uuidString + receipt }
    public var data: JSONValue { payload["data"] == .null ? payload : payload["data"] }
    public var receipt: String { data["receiptNumber"].text }
    public var form: String { data["formType"].text }
    public var applicant: String { data["applicantName"].text }
    public var events: [JSONValue] { data["events"].items.sorted { (CaseClock.parse(CaseClock.event($0).1) ?? .distantPast) > (CaseClock.parse(CaseClock.event($1).1) ?? .distantPast) } }
    public var status: String { CasePresentation(record: self).headline }
    public var needsAction: Bool { data["actionRequired"].flag == true }
}
// Raw status endpoint data stays separate from the original /cases response.
struct OfficialCaseStatus: Codable, Sendable {
    var payload: JSONValue
    var fetchedAt: Date
    var data: JSONValue { payload["data"] == .null ? payload : payload["data"] }
    var title: String { CaseStatusText.plain(data["statusTitle"].text) }
    var description: String { CaseStatusText.plain(data["statusText"].text) }
    var jurisdiction: String { data["jurisdiction"].text.trimmingCharacters(in: .whitespacesAndNewlines) }
    var jurisdictionDescription: String { CaseStatusText.plain(data["jurisdictionDescription"].text) }
}
enum CaseStatusText {
    static func plain(_ html: String) -> String {
        var text = html.replacingOccurrences(of: "(?is)<(script|style)\\b[^>]*>.*?</\\1\\s*>|<!--.*?-->", with: "", options: .regularExpression)
            .replacingOccurrences(of: "(?i)<br\\s*/?>|</p\\s*>", with: "\n", options: .regularExpression)
            .replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression)
        let regex = try! NSRegularExpression(pattern: "&#(x[0-9a-fA-F]+|[0-9]+);")
        for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            guard let range = Range(match.range, in: text), let digits = Range(match.range(at: 1), in: text) else { continue }
            let value = String(text[digits]); let hex = value.lowercased().hasPrefix("x")
            if let number = UInt32(hex ? String(value.dropFirst()) : value, radix: hex ? 16 : 10), let scalar = UnicodeScalar(number) { text.replaceSubrange(range, with: String(scalar)) }
        }
        for (entity, value) in [("&nbsp;", " "), ("&quot;", "\""), ("&apos;", "'"), ("&lt;", "<"), ("&gt;", ">"), ("&amp;", "&")] { text = text.replacingOccurrences(of: entity, with: value) }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
struct CaseSessionAccess: Codable, Sendable {
    private(set) var blocked: Set<UUID> = []
    func canRead(_ id: UUID) -> Bool { !blocked.contains(id) }
    mutating func suspend(_ id: UUID) { blocked.insert(id) }
    mutating func authenticated(_ id: UUID) { blocked.remove(id) }
}
public struct BulletinHistoryMetadata: Codable, Sendable {
    public struct Notice: Codable, Sendable {
        public var publishedOn: String?
        public var sourceURL: String?
    }
    public struct Record: Codable, Sendable {
        public var officialPublishedOn: String?
        public var officialDocumentDate: String?
        public var uscis: Notice?
    }
    public var schemaVersion = 1
    public var months: [String: Record]
    public var isValid: Bool {
        schemaVersion == 1 && months.count <= 600 && months.allSatisfy { month, record in
            CalendarDate.parse(month + "-01") != nil &&
            [record.officialPublishedOn, record.officialDocumentDate, record.uscis?.publishedOn].compactMap { $0 }.allSatisfy { CalendarDate.parse($0) != nil } &&
            (record.uscis?.sourceURL == nil || URL(string: record.uscis!.sourceURL!).map { $0.scheme == "https" && $0.host == "www.uscis.gov" } == true)
        }
    }
    public func merging(_ incoming: Self) -> Self {
        var result = incoming
        result.months = months.merging(incoming.months) { old, new in
            Record(officialPublishedOn: new.officialPublishedOn ?? old.officialPublishedOn, officialDocumentDate: new.officialDocumentDate ?? old.officialDocumentDate,
                   uscis: Notice(publishedOn: new.uscis?.publishedOn ?? old.uscis?.publishedOn, sourceURL: new.uscis?.sourceURL ?? old.uscis?.sourceURL))
        }
        return result
    }
}
public enum BulletinFreshness {
    public static func shouldRefresh(checkedAt: Date?, now: Date = Date(), force: Bool = false) -> Bool {
        guard !force, let checkedAt else { return true }
        let elapsed = now.timeIntervalSince(checkedAt)
        return elapsed < 0 || elapsed >= 300
    }
}
public struct BulletinSnapshot: Codable, Sendable {
    public var snapshot: String
    public var latest: String
    public var publicationDates: [String: String]? = nil
    public var uscisCharts: [String: [String: String]]
    public var months: [String: [String: [String: [String: String]]]]
    public var uscisChartExceptions: [String: [String: [String: [String: String]]]]? = nil
    public var historyMetadata: BulletinHistoryMetadata? = nil
    public var historyMetadataHash: String? = nil
    // Device-only provenance. CDN/GitHub snapshots never set this field. Keep
    // directly verified months authoritative even while the CDN still lags.
    public var locallyVerifiedMonths: Set<String>? = nil
    public func uscisPublishedOn(_ month: String) -> String? { historyMetadata?.months[month]?.uscis?.publishedOn }
    public func cutoff(_ month: String, kind: String, chart: String, category: String, country: String) -> String? { months[month]?[kind + "_" + chart]?[category]?[country] }
    public func filingChart(_ month: String, kind: String, category: String, country: String = "ROW") -> String? { uscisChartExceptions?[month]?[kind]?[category]?[country] ?? uscisCharts[month]?[kind] }
    // Missing fields mean unknown, never a deletion of a previously fetched value.
    // Merge at commit time so a request started earlier cannot erase a later refresh.
    public func merging(_ incoming: BulletinSnapshot) -> BulletinSnapshot {
        var result = incoming
        result.latest = max(latest, incoming.latest)
        result.months = months.merging(incoming.months) { _, new in new }
        result.uscisCharts = uscisCharts.merging(incoming.uscisCharts) { old, new in old.merging(new) { _, value in value } }
        result.publicationDates = (publicationDates ?? [:]).merging(incoming.publicationDates ?? [:]) { _, new in new }
        result.historyMetadata = historyMetadata.map { old in incoming.historyMetadata.map { old.merging($0) } ?? old } ?? incoming.historyMetadata
        result.historyMetadataHash = incoming.historyMetadataHash ?? historyMetadataHash
        result.uscisChartExceptions = (uscisChartExceptions ?? [:]).merging(incoming.uscisChartExceptions ?? [:]) { old, new in old.merging(new) { categories, updates in categories.merging(updates) { countries, values in countries.merging(values) { _, value in value } } } }
        let protected = locallyVerifiedMonths ?? []
        let refreshed = incoming.locallyVerifiedMonths ?? []
        result.locallyVerifiedMonths = protected.union(refreshed)
        for month in protected.subtracting(refreshed) {
            if let value = months[month] { result.months[month] = value }
            if let rules = uscisCharts[month] { result.uscisCharts[month] = (result.uscisCharts[month] ?? [:]).merging(rules) { _, official in official } }
            if let date = publicationDates?[month] { result.publicationDates?[month] = date }
            if let record = historyMetadata?.months[month] {
                let old = BulletinHistoryMetadata(months: [month: record])
                result.historyMetadata = result.historyMetadata.map { $0.merging(old) } ?? old
            }
            if let values = uscisChartExceptions?[month] { result.uscisChartExceptions?[month] = values }
        }
        if !protected.isEmpty { result.historyMetadataHash = nil }
        result.snapshot = max(snapshot, incoming.snapshot)
        return result
    }
}
public enum CalendarDate {
    private static let utcCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()
    public static func parse(_ text: String) -> Date? {
        // API calendar dates are exactly ASCII YYYY-MM-DD, independent of locale.
        // Constructing an ICU DateFormatter here blocked every screen transition.
        let bytes = Array(text.utf8)
        guard bytes.count == 10, bytes[4] == 45, bytes[7] == 45 else { return nil }
        func number(_ range: Range<Int>) -> Int? {
            var value = 0
            for index in range {
                guard (48...57).contains(bytes[index]) else { return nil }
                value = value * 10 + Int(bytes[index] - 48)
            }
            return value
        }
        guard let year = number(0..<4), year > 0, let month = number(5..<7), (1...12).contains(month),
              let day = number(8..<10), (1...31).contains(day),
              let date = utcCalendar.date(from: DateComponents(year: year, month: month, day: day)) else { return nil }
        let actual = utcCalendar.dateComponents([.year, .month, .day], from: date)
        guard actual.year == year, actual.month == month, actual.day == day else { return nil }
        return date
    }
    public static func eligible(pd: String, cutoff: String?) -> Bool { guard parse(pd) != nil, let cutoff else { return false }; return cutoff == "C" || (parse(cutoff) != nil && pd < cutoff) }
    public static func days(from: String, to: String) -> Int? { guard let a = parse(from), let b = parse(to) else { return nil }; var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 0)!; return calendar.dateComponents([.day], from: a, to: b).day }
    public static func today(in zone: TimeZone = .current, now: Date = Date()) -> String {
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day], from: now)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
    public static func previousMonth(_ month: String) -> String {
        guard let date = parse(month + "-01"), let previous = utcCalendar.date(byAdding: .month, value: -1, to: date) else { return month }
        let parts = utcCalendar.dateComponents([.year, .month], from: previous)
        return String(format: "%04d-%02d", parts.year!, parts.month!)
    }
}

public struct HistoryPoint: Identifiable, Sendable {
    public var month: String
    public var date: Date
    public var segment: Int
    public var id: String { month }
}
extension BulletinSnapshot {
    public func history(kind: String, chart: String, category: String, country: String, through: String, limit: Int) -> [HistoryPoint] {
        var segment = 0
        var points: [HistoryPoint] = []
        for month in months.keys.sorted().filter({ $0 <= through }).suffix(limit) {
            guard let value = cutoff(month, kind: kind, chart: chart, category: category, country: country), let date = CalendarDate.parse(value) else { segment += 1; continue }
            points.append(HistoryPoint(month: month, date: date, segment: segment))
        }
        return points
    }
}
