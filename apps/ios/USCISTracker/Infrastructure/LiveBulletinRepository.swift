import Foundation

enum BulletinOrigin: String, Codable, Sendable {
    case r2, github, official
    var title: String { switch self { case .r2: "R2"; case .github: "GitHub upstream"; case .official: "Official Website" } }
    var url: URL { switch self { case .r2: BulletinConfiguration.baseURL; case .github: URL(string: "https://github.com/armanckeser/visa-bulletin-data")!; case .official: OfficialBulletinParser.indexURL } }
}
struct FetchedBulletin: Codable, Sendable {
    var schemaVersion = 2
    let snapshot: BulletinSnapshot
    let origin: BulletinOrigin
    let checkedAt: Date
}

// Shared by Priority, Visa Bulletin and History. There is no bundled-data fallback.
actor LiveBulletinRepository {
    private let r2: BulletinRepository
    private let upstream: GitHubBulletinRepository
    init(http: any PublicJSONTransport = HTTPClient()) { r2 = BulletinRepository(http: http); upstream = GitHubBulletinRepository(http: http) }
    func refresh(current: BulletinSnapshot?) async throws -> FetchedBulletin {
        do { return FetchedBulletin(snapshot: try await r2.refresh(current: current), origin: .r2, checkedAt: Date()) }
        catch is CancellationError { throw CancellationError() }
        catch { return FetchedBulletin(snapshot: try await upstream.refresh(), origin: .github, checkedAt: Date()) }
    }
}

struct UpstreamBulletinRow: Decodable, Sendable {
    let bulletin: String
    let chart: String
    let kind: String
    let category: String
    let country: String
    let status: String
    let date: String?
}
actor GitHubBulletinRepository {
    static let rowsURL = URL(string: "https://raw.githubusercontent.com/armanckeser/visa-bulletin-data/main/data/visa_bulletin.json")!
    static let chartsURL = URL(string: "https://raw.githubusercontent.com/armanckeser/visa-bulletin-data/main/data/uscis_chart.json")!
    private let http: any PublicJSONTransport
    private var cached: [URL: Data] = [:]
    private var etags: [URL: String] = [:]
    init(http: any PublicJSONTransport) { self.http = http }
    func refresh() async throws -> BulletinSnapshot {
        let rows = try await read(Self.rowsURL)
        let charts = try await read(Self.chartsURL)
        let value = try Self.normalize(rows: rows.0, charts: charts.0, fetchedAt: Date())
        cached[Self.rowsURL] = rows.0; cached[Self.chartsURL] = charts.0
        etags[Self.rowsURL] = rows.1; etags[Self.chartsURL] = charts.1
        return value
    }
    private func read(_ url: URL) async throws -> (Data, String?) {
        let (data, response) = try await http.get(url, etag: etags[url])
        guard response.url?.scheme == "https", response.url?.host == url.host, response.url?.path == url.path else { throw BulletinSyncError.invalidData }
        if response.statusCode == 304, let previous = cached[url] { return (previous, etags[url]) }
        guard response.statusCode == 200, !data.isEmpty, data.count <= 20_000_000 else { throw BulletinSyncError.invalidData }
        return (data, response.value(forHTTPHeaderField: "ETag"))
    }
    static func normalize(rows data: Data, charts chartsData: Data, fetchedAt: Date) throws -> BulletinSnapshot {
        let rows = try JSONDecoder().decode([UpstreamBulletinRow].self, from: data)
        let charts = try JSONDecoder().decode([String: [String: String]].self, from: chartsData)
        guard (1...100_000).contains(rows.count), charts.allSatisfy({ BulletinManifest.month($0.key) && $0.value.allSatisfy { ["family", "employment"].contains($0.key) && ["final_action", "dates_for_filing"].contains($0.value) } }) else { throw BulletinSyncError.invalidData }
        var months: [String: BulletinRepository.Month] = [:]
        for row in rows {
            guard BulletinManifest.month(row.bulletin), ["final_action", "dates_for_filing"].contains(row.chart), ["family", "employment"].contains(row.kind), row.category.range(of: "^[A-Z0-9_]{1,80}$", options: .regularExpression) != nil else { throw BulletinSyncError.invalidData }
            let value: String
            switch row.status {
            case "current": value = "C"
            case "unavailable": value = "U"
            case "date": guard let date = row.date, CalendarDate.parse(date) != nil else { throw BulletinSyncError.invalidData }; value = date
            default: throw BulletinSyncError.invalidData
            }
            let table = row.kind + (row.chart == "final_action" ? "_a" : "_b")
            if let existing = months[row.bulletin]?[table]?[row.category]?[row.country], existing != value { throw BulletinSyncError.invalidData }
            months[row.bulletin, default: [:]][table, default: [:]][row.category, default: [:]][row.country] = value
        }
        guard let latest = months.keys.max(), months.count <= 600 else { throw BulletinSyncError.invalidData }
        for month in months.values { try BulletinRepository.validateMonth(month) }
        let formatter = DateFormatter(); formatter.dateFormat = "yyyy-MM-dd"; formatter.timeZone = TimeZone(secondsFromGMT: 0); formatter.locale = Locale(identifier: "en_US_POSIX")
        return BulletinSnapshot(snapshot: formatter.string(from: fetchedAt), latest: latest, uscisCharts: charts, months: months)
    }
}
