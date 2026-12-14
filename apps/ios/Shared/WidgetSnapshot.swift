import Foundation

// Widget storage contains display fields only: no cookies, tokens or raw case payloads.
struct WidgetCase: Codable, Identifiable, Sendable {
    let id: String
    let accountID: String
    let form: String
    let receipt: String
    let applicant: String
    let status: String
    let received: String
    let updated: Date?
    let tone: String
    var phase: Int? = nil
    var symbol: String? = nil
    var officialDescription: String? = nil
}
struct WidgetAccount: Codable, Identifiable, Sendable { let id: String; let name: String }
struct WidgetSnapshot: Codable, Sendable {
    var schema = 1
    let checkedAt: Date?
    let cases: [WidgetCase]
    let accounts: [WidgetAccount]
    let hideReceipt: Bool
    let language: String
    let timeZone: String
    static let empty = WidgetSnapshot(checkedAt: nil, cases: [], accounts: [], hideReceipt: false, language: "system", timeZone: "local")
}
enum WidgetSnapshotStore {
    static let group = "group.app.uscistracker.shared"
    static var url: URL? { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent("widget-display-v1.json") }
    static func read() -> WidgetSnapshot {
        guard let url, let data = try? Data(contentsOf: url), data.count <= 1_000_000, let value = try? JSONDecoder().decode(WidgetSnapshot.self, from: data), value.schema == 1 else { return .empty }
        return value
    }
    static func write(_ value: WidgetSnapshot) throws {
        guard let url else { throw CocoaError(.fileWriteNoPermission) }
        try JSONEncoder().encode(value).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
enum WidgetCalendar {
    static func target(_ received: String, days: Int) -> Date? {
        guard let start = day(received) else { return nil }
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar.date(byAdding: .day, value: max(1, min(3650, days)), to: start)
    }
    static func day(_ raw: String) -> Date? {
        let parts = raw.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        guard let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return nil }
        let actual = calendar.dateComponents([.year, .month, .day], from: date)
        return actual.year == parts[0] && actual.month == parts[1] && actual.day == parts[2] ? date : nil
    }
    static func elapsed(_ received: String, now: Date, timeZone: String) -> Int? {
        guard let start = day(received) else { return nil }
        var local = Calendar(identifier: .gregorian); local.timeZone = timeZone == "local" ? .current : TimeZone(identifier: timeZone) ?? .current
        let parts = local.dateComponents([.year, .month, .day], from: now)
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(secondsFromGMT: 0)!
        guard let end = utc.date(from: parts) else { return nil }
        return max(0, utc.dateComponents([.day], from: start, to: end).day ?? 0)
    }
}
enum WidgetDisplayMode: String, Sendable { case elapsed, countdown, status, statusWithDescription, all }
enum WidgetLayoutSize: Sendable {
    case small, medium, large, extraLarge
    var modes: [WidgetDisplayMode] {
        switch self {
        case .small: [.elapsed, .countdown]
        case .medium: [.elapsed, .countdown, .status]
        case .large: [.statusWithDescription, .all]
        case .extraLarge: [.all]
        }
    }
    var caseLimit: Int { self == .extraLarge ? 4 : self == .large ? 3 : 1 }
}
