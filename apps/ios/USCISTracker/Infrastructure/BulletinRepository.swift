import Foundation
import CryptoKit

enum BulletinConfiguration {
    // Public data only; replace with a cached custom domain before production.
    static let baseURL = URL(string: "https://pub-5d9874c5e6e04631bca5e28e46013887.r2.dev")!
}

protocol PublicJSONTransport: Sendable {
    func get(_ url: URL, etag: String?) async throws -> (Data, HTTPURLResponse)
}

struct BulletinManifest: Decodable, Sendable {
    struct Entry: Decodable, Sendable { let key: String; let sha256: String; let bytes: Int }
    let schemaVersion: Int
    let release: String
    let snapshot: String
    let latest: String
    let uscisCharts: [String: [String: String]]
    let months: [String: Entry]
    let publicationDates: [String: String]?
    let uscisChartExceptions: [String: [String: [String: [String: String]]]]?
    let historyMetadata: Entry?
    func validate() throws {
        guard schemaVersion == 1, Self.hash(release), CalendarDate.parse(snapshot) != nil,
              (1...600).contains(months.count), months[latest] != nil, latest == months.keys.max(),
              (historyMetadata.map { $0.key == "v1/releases/\(release)/history-metadata.json" && Self.hash($0.sha256) && (2...2_000_000).contains($0.bytes) } ?? true),
              (publicationDates ?? [:]).allSatisfy({ months[$0.key] != nil && CalendarDate.parse($0.value) != nil }),
              (uscisChartExceptions ?? [:]).allSatisfy({ month, kinds in
                  Self.month(month) && kinds.allSatisfy { kind, categories in
                      ["family", "employment"].contains(kind) && categories.allSatisfy { category, countries in
                          category.range(of: "^[A-Z0-9_]{1,80}$", options: .regularExpression) != nil && countries.allSatisfy { country, chart in
                              ["CN", "IN", "MX", "PH", "ROW", "SV_GT_HN", "VN"].contains(country) && ["final_action", "dates_for_filing"].contains(chart)
                          }
                      }
                  }
              }),
              uscisCharts.allSatisfy({ month, charts in
                  Self.month(month) && charts.allSatisfy { ["family", "employment"].contains($0.key) && ["final_action", "dates_for_filing"].contains($0.value) }
              }), months.allSatisfy({ month, entry in
                  Self.month(month) && entry.key == "v1/releases/\(release)/months/\(month).json" && Self.hash(entry.sha256) && (2...2_000_000).contains(entry.bytes)
              }) else { throw BulletinSyncError.invalidData }
    }
    static func month(_ value: String) -> Bool { value.count == 7 && CalendarDate.parse(value + "-01") != nil }
    static func hash(_ value: String) -> Bool { value.count == 64 && value.allSatisfy { "0123456789abcdef".contains($0) } }
}

enum BulletinSyncError: LocalizedError {
    case invalidData, unavailable
    var errorDescription: String? {
        switch self {
        case .invalidData: "The cloud bulletin could not be verified. Your saved data is unchanged."
        case .unavailable: "The cloud bulletin is unavailable. Showing your saved snapshot."
        }
    }
}

// One transaction per manifest. Failed downloads never replace a working snapshot.
actor BulletinRepository {
    typealias Month = [String: [String: [String: String]]]
    private let http: any PublicJSONTransport
    private let base: URL
    private var etag: String?
    private var validated: BulletinSnapshot?
    init(base: URL = BulletinConfiguration.baseURL, http: any PublicJSONTransport = HTTPClient()) { self.base = base; self.http = http }
    func refresh(current: BulletinSnapshot?) async throws -> BulletinSnapshot {
        let (data, response) = try await http.get(base.appending(path: "v1/manifest.json"), etag: etag)
        try checkOrigin(response)
        if response.statusCode == 304 { guard let validated else { throw BulletinSyncError.invalidData }; return validated }
        guard data.count <= 512_000 else { throw BulletinSyncError.invalidData }
        let manifest = try JSONDecoder().decode(BulletinManifest.self, from: data)
        try manifest.validate()
        var months: [String: Month] = [:]
        for month in manifest.months.keys.sorted() {
            let entry = manifest.months[month]!
            if let existing = current?.months[month], try Self.digest(existing) == entry.sha256 {
                months[month] = existing
            } else {
                let (payload, shardResponse) = try await http.get(base.appending(path: entry.key), etag: nil)
                try checkOrigin(shardResponse)
                guard shardResponse.statusCode == 200, payload.count == entry.bytes, Self.digest(payload) == entry.sha256 else { throw BulletinSyncError.invalidData }
                let value = try JSONDecoder().decode(Month.self, from: payload)
                try Self.validateMonth(value)
                months[month] = value
            }
        }
        var updated = BulletinSnapshot(snapshot: manifest.snapshot, latest: manifest.latest, publicationDates: manifest.publicationDates, uscisCharts: manifest.uscisCharts, months: months, uscisChartExceptions: manifest.uscisChartExceptions)
        if let entry = manifest.historyMetadata {
            if current?.historyMetadataHash == entry.sha256, let metadata = current?.historyMetadata { updated.historyMetadata = metadata }
            else {
                let (payload, metadataResponse) = try await http.get(base.appending(path: entry.key), etag: nil)
                try checkOrigin(metadataResponse)
                guard metadataResponse.statusCode == 200, payload.count == entry.bytes, Self.digest(payload) == entry.sha256 else { throw BulletinSyncError.invalidData }
                let metadata = try JSONDecoder().decode(BulletinHistoryMetadata.self, from: payload)
                guard metadata.isValid else { throw BulletinSyncError.invalidData }
                updated.historyMetadata = metadata
            }
            updated.historyMetadataHash = entry.sha256
        }
        validated = updated
        etag = response.value(forHTTPHeaderField: "ETag")
        return updated
    }
    private func checkOrigin(_ response: HTTPURLResponse) throws {
        guard response.url?.scheme == "https", response.url?.host == base.host, response.statusCode == 200 || response.statusCode == 304 else { throw BulletinSyncError.unavailable }
    }
    static func validateMonth(_ value: Month) throws {
        guard !value.isEmpty, value.keys.allSatisfy({ ["employment_a", "employment_b", "family_a", "family_b"].contains($0) }),
              value.values.allSatisfy({ !$0.isEmpty && $0.values.allSatisfy { countries in
                  !countries.isEmpty && countries.allSatisfy { ["CN", "IN", "MX", "PH", "ROW", "SV_GT_HN", "VN"].contains($0.key) && ($0.value == "C" || $0.value == "U" || CalendarDate.parse($0.value) != nil) }
              } }) else { throw BulletinSyncError.invalidData }
    }
    static func digest(_ value: Month) throws -> String { digest(try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys, .withoutEscapingSlashes])) }
    static func digest(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
}
