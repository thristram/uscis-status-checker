import Foundation

// The caller may be SwiftUI's short-lived .refreshable task. Presentation must
// not cancel this operation; only an explicit user Close calls cancel().
@MainActor final class OfficialRefreshOperation {
    private var task: Task<Void, Never>?
    func run(_ operation: @escaping @MainActor @Sendable () async -> Void) async {
        if let task { await task.value; return }
        let task = Task { await operation() }
        self.task = task
        await task.value
        self.task = nil
    }
    func cancel() { task?.cancel() }
}

// Official, public-only refresh. Parse every requested page before committing a snapshot.
actor OfficialBulletinRepository {
    func refresh(current: BulletinSnapshot?, now: Date = Date(), read: @Sendable (URL) async throws -> String) async throws -> BulletinSnapshot {
        let links = try OfficialBulletinParser.links(await read(OfficialBulletinParser.indexURL))
        guard let latest = links.first else { throw OfficialBulletinError.noBulletins }
        let currentMonth = String(CalendarDate.today(now: now).prefix(7))
        let requested = [latest] + links.filter { $0.month == currentMonth && $0.month != latest.month }
        var result = current ?? BulletinSnapshot(snapshot: CalendarDate.today(now: now), latest: latest.month, uscisCharts: [:], months: [:])
        for link in requested {
            let parsed = try OfficialBulletinParser.parse(await read(link.url), month: link.month)
            try BulletinRepository.validateMonth(parsed.tables)
            result.months[parsed.month] = parsed.tables
            result.locallyVerifiedMonths = (result.locallyVerifiedMonths ?? []).union([parsed.month])
            if let published = parsed.published { result.publicationDates = (result.publicationDates ?? [:]).merging([parsed.month: published]) { _, new in new } }
        }
        // Rule failure does not discard verified DOS tables, but never invents a rule.
        if let html = try? await read(OfficialBulletinParser.rulesURL) {
            for (month, rules) in OfficialBulletinParser.rules(html) { result.uscisCharts[month] = (result.uscisCharts[month] ?? [:]).merging(rules) { _, new in new } }
            let pages = OfficialBulletinParser.uscisMonthLinks(html)
            for month in Set(requested.map(\.month)).sorted() {
                if let url = pages[month], let page = try? await read(url),
                   let published = OfficialBulletinParser.publicationDate(page), !OfficialBulletinParser.isChallenge(page),
                   OfficialBulletinParser.matches("<h1\\b[^>]*>(.*?)</h1>", page).contains(where: { heading in
                       let value = OfficialBulletinParser.text(heading[1]).lowercased()
                       return value.contains(OfficialBulletinParser.monthNames[Int(month.suffix(2))! - 1] + " " + month.prefix(4))
                   }) {
                    var metadata = result.historyMetadata ?? BulletinHistoryMetadata(months: [:])
                    var record = metadata.months[month] ?? .init()
                    record.uscis = .init(publishedOn: published, sourceURL: url.absoluteString)
                    metadata.months[month] = record; result.historyMetadata = metadata
                }
            }
        }
        try Task.checkCancellation()
        result.latest = max(result.latest, latest.month); result.snapshot = CalendarDate.today(now: now)
        result.historyMetadataHash = nil // The local metadata is no longer the original CDN shard.
        return result
    }
}
