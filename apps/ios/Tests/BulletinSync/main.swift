import Foundation

actor FixtureTransport: PublicJSONTransport {
    struct Reply: Sendable { var data: Data; var status = 200; var host: String? }
    var replies: [String: Reply]
    var requests: [(String, String?)] = []
    init(_ replies: [String: Reply]) { self.replies = replies }
    func set(_ path: String, _ reply: Reply) { replies[path] = reply }
    func get(_ url: URL, etag: String?) async throws -> (Data, HTTPURLResponse) {
        requests.append((url.path, etag))
        guard let reply = replies[url.path] else { throw URLError(.fileDoesNotExist) }
        let actualURL = reply.host.map { URL(string: "https://\($0)\(url.path)")! } ?? url
        return (reply.data, HTTPURLResponse(url: actualURL, statusCode: reply.status, httpVersion: nil, headerFields: ["ETag":"\"fixture-v1\""])!)
    }
    func count() -> Int { requests.count }
    func lastETag() -> String? { requests.last?.1 }
    func lastManifestETag() -> String? { requests.last { $0.0 == "/v1/manifest.json" }?.1 }
}

var checks = 0
@MainActor func check(_ value: Bool, _ message: String) { precondition(value, message); checks += 1; print("PASS \(message)") }
@MainActor func expectFailure(_ message: String, _ work: () async throws -> Void) async { do { try await work(); fatalError(message) } catch { check(true, message) } }

let root = URL(filePath: CommandLine.arguments[1])
let snapshot = try JSONDecoder().decode(BulletinSnapshot.self, from: Data(contentsOf: root.appending(path: "design/mock/data/bulletins.json")))
let publicFolder = root.appending(path: ".build/bulletin-public")
let manifestData = try Data(contentsOf: publicFolder.appending(path: "v1/manifest.json"))
let manifest = try JSONDecoder().decode(BulletinManifest.self, from: manifestData)
try manifest.validate()
var replies: [String: FixtureTransport.Reply] = ["/v1/manifest.json": .init(data: manifestData)]
for entry in manifest.months.values { replies["/" + entry.key] = .init(data: try Data(contentsOf: publicFolder.appending(path: entry.key))) }
let transport = FixtureTransport(replies)
let repository = BulletinRepository(http: transport)
let first = try await repository.refresh(current: snapshot)
check(first.months == snapshot.months && first.uscisCharts == snapshot.uscisCharts, "real 135-month export roundtrips without losing historical country columns")
check(await transport.count() == 1, "identical bundled months require only one manifest request")
let dateMetadata = Data(#"{"schemaVersion":1,"months":{"2026-12":{"uscis":{"publishedOn":"2026-11-27","sourceURL":"https://www.uscis.gov/monthly-public-page"}}}}"#.utf8)
let metadataKey = "v1/releases/\(manifest.release)/history-metadata.json"
var metadataManifest = try JSONSerialization.jsonObject(with: manifestData) as! [String: Any]
metadataManifest["historyMetadata"] = ["key":metadataKey,"sha256":BulletinRepository.digest(dateMetadata),"bytes":dateMetadata.count]
var metadataReplies = replies
metadataReplies["/v1/manifest.json"] = .init(data: try JSONSerialization.data(withJSONObject: metadataManifest))
metadataReplies["/" + metadataKey] = .init(data: dateMetadata)
let metadataHTTP = FixtureTransport(metadataReplies)
let withDates = try await BulletinRepository(http: metadataHTTP).refresh(current: snapshot)
let metadataRequestCount = await metadataHTTP.count()
check(withDates.uscisPublishedOn("2026-12") == "2026-11-27" && metadataRequestCount == 2, "date metadata is verified and downloaded once without redownloading unchanged months")
let restoredDates = try JSONDecoder().decode(BulletinSnapshot.self, from: JSONEncoder().encode(withDates))
let warmMetadataHTTP = FixtureTransport(metadataReplies)
let warmDates = try await BulletinRepository(http: warmMetadataHTTP).refresh(current: restoredDates)
let warmMetadataCount = await warmMetadataHTTP.count()
check(warmDates.uscisPublishedOn("2026-12") == "2026-11-27" && warmMetadataCount == 1, "persisted metadata hash avoids a second metadata download after relaunch")
var corruptMetadataReplies = metadataReplies
corruptMetadataReplies["/" + metadataKey] = .init(data: Data("{}".utf8))
await expectFailure("corrupt date evidence cannot replace a verified cache") { _ = try await BulletinRepository(http: FixtureTransport(corruptMetadataReplies)).refresh(current: snapshot) }
var datedManifest = try JSONSerialization.jsonObject(with: manifestData) as! [String: Any]
datedManifest["publicationDates"] = [snapshot.latest: "2026-11-12"]
var datedReplies = replies
datedReplies["/v1/manifest.json"] = .init(data: try JSONSerialization.data(withJSONObject: datedManifest))
let dated = try await BulletinRepository(http: FixtureTransport(datedReplies)).refresh(current: snapshot)
check(dated.publicationDates?[snapshot.latest] == "2026-11-12", "explicit publication metadata survives R2 manifest decoding")
datedManifest["publicationDates"] = [snapshot.latest: "2026-02-30"]
let invalidDatesHTTP = FixtureTransport(["/v1/manifest.json": .init(data: try JSONSerialization.data(withJSONObject: datedManifest))])
await expectFailure("invalid publication date rejects the manifest before downloading shards") { _ = try await BulletinRepository(http: invalidDatesHTTP).refresh(current: snapshot) }
await transport.set("/v1/manifest.json", .init(data: Data(), status: 304))
let unchanged = try await repository.refresh(current: first)
let reusedETag = await transport.lastETag()
check(unchanged.months == first.months && reusedETag == "\"fixture-v1\"", "ETag is reused and 304 preserves the snapshot")

let month = snapshot.latest
let key = manifest.months[month]!.key
var stale = snapshot
stale.months[month]?["employment_a"]?["EB3"]?["CN"] = "1900-01-01"
let deltaHTTP = FixtureTransport(replies)
let deltaRepository = BulletinRepository(http: deltaHTTP)
let delta = try await deltaRepository.refresh(current: stale)
let deltaCount = await deltaHTTP.count()
check(delta.months == snapshot.months && deltaCount == 2, "a changed month alone is downloaded and restored")

await deltaHTTP.set("/v1/manifest.json", .init(data: Data(), status: 304))
let cachedTransaction = try await deltaRepository.refresh(current: stale)
check(cachedTransaction.months == snapshot.months, "304 reuses last verified transaction even if caller could not persist it")

let corruptHTTP = FixtureTransport(replies)
await corruptHTTP.set("/" + key, .init(data: Data("broken".utf8)))
let corruptRepository = BulletinRepository(http: corruptHTTP)
await expectFailure("corrupt shard is rejected before publication") { _ = try await corruptRepository.refresh(current: stale) }
check(stale.months[month]?["employment_a"]?["EB3"]?["CN"] == "1900-01-01", "failed sync leaves input snapshot intact")
await corruptHTTP.set("/" + key, replies["/" + key]!)
_ = try await corruptRepository.refresh(current: stale)
check(await corruptHTTP.lastManifestETag() == nil, "failed transaction does not advance the manifest ETag")

var malicious = try JSONSerialization.jsonObject(with: manifestData) as! [String: Any]
var entries = malicious["months"] as! [String: [String: Any]]
entries[month]?["key"] = "https://untrusted.example/credentials"
malicious["months"] = entries
let maliciousHTTP = FixtureTransport(["/v1/manifest.json": .init(data: try JSONSerialization.data(withJSONObject: malicious))])
let maliciousRepository = BulletinRepository(http: maliciousHTTP)
await expectFailure("absolute URLs and traversal keys in manifests are rejected") { _ = try await maliciousRepository.refresh(current: snapshot) }
check(await maliciousHTTP.count() == 1, "invalid manifest triggers no shard request")

var invalid = snapshot.months[month]!
invalid["employment_a"]?["EB3"]?["CN"] = "2026-02-30"
let invalidData = try JSONSerialization.data(withJSONObject: invalid, options: [.sortedKeys, .withoutEscapingSlashes])
var invalidManifest = try JSONSerialization.jsonObject(with: manifestData) as! [String: Any]
var invalidEntries = invalidManifest["months"] as! [String: [String: Any]]
invalidEntries[month]?["sha256"] = BulletinRepository.digest(invalidData)
invalidEntries[month]?["bytes"] = invalidData.count
invalidManifest["months"] = invalidEntries
var invalidReplies = replies
invalidReplies["/v1/manifest.json"] = .init(data: try JSONSerialization.data(withJSONObject: invalidManifest))
invalidReplies["/" + key] = .init(data: invalidData)
let invalidRepository = BulletinRepository(http: FixtureTransport(invalidReplies))
await expectFailure("hash-matching payload with impossible cutoff date is rejected") { _ = try await invalidRepository.refresh(current: snapshot) }

let wrongOrigin = BulletinRepository(http: FixtureTransport(["/v1/manifest.json": .init(data: manifestData, host: "untrusted.example")]))
await expectFailure("cross-origin redirects are rejected") { _ = try await wrongOrigin.refresh(current: snapshot) }
let missingRepository = BulletinRepository(http: FixtureTransport([:]))
await expectFailure("network failure is propagated without replacing local data") { _ = try await missingRepository.refresh(current: snapshot) }
print("\(checks) bulletin sync checks passed")

let coldHTTP = FixtureTransport(replies)
let cold = try await BulletinRepository(http: coldHTTP).refresh(current: nil)
let coldCount = await coldHTTP.count()
check(cold.months == snapshot.months && coldCount == snapshot.months.count + 1, "cold install downloads a real manifest and every required shard without a bundled snapshot")
let liveRows = Data(#"[{"bulletin":"2026-11","chart":"final_action","kind":"employment","category":"EB3","country":"CN","status":"date","date":"2022-01-01"},{"bulletin":"2026-12","chart":"final_action","kind":"employment","category":"EB3","country":"CN","status":"current","date":""}]"#.utf8)
let liveCharts = Data(#"{"2026-11":{"employment":"dates_for_filing"}}"#.utf8)
let upstream = try GitHubBulletinRepository.normalize(rows: liveRows, charts: liveCharts, fetchedAt: Date())
check(upstream.latest == "2026-12" && upstream.cutoff("2026-12", kind: "employment", chart: "a", category: "EB3", country: "CN") == "C", "live upstream rows preserve date and Current semantics")
check(upstream.uscisCharts["2026-12"] == nil, "upstream fallback never invents missing USCIS filing rules")
let fallbackHTTP = FixtureTransport([
    GitHubBulletinRepository.rowsURL.path: .init(data: liveRows),
    GitHubBulletinRepository.chartsURL.path: .init(data: liveCharts)
])
let fallback = try await LiveBulletinRepository(http: fallbackHTTP).refresh(current: nil)
check(fallback.origin == .github && fallback.snapshot.months.count == 2, "failed R2 cold start falls back to the approved live upstream and reports GitHub as source")
let onlyR2 = try await LiveBulletinRepository(http: FixtureTransport(replies)).refresh(current: nil)
check(onlyR2.origin == .r2, "successful R2 result is labeled R2")
let allFailed = LiveBulletinRepository(http: FixtureTransport([:]))
await expectFailure("without cache and successful network there is no fallback fixture") { _ = try await allFailed.refresh(current: nil) }
if CommandLine.arguments.count == 4 {
    let actualRows = try Data(contentsOf: URL(filePath: CommandLine.arguments[2]))
    let actualCharts = try Data(contentsOf: URL(filePath: CommandLine.arguments[3]))
    let actual = try GitHubBulletinRepository.normalize(rows: actualRows, charts: actualCharts, fetchedAt: Date())
    check(actual.months.count >= 100, "downloaded upstream payload normalizes with historical coverage")
    print("Actual upstream: \(actual.months.count) months through \(actual.latest)")
}
print("\(checks) total bulletin network checks passed")

var locallyVerified = snapshot
locallyVerified.uscisCharts["2026-12"] = ["employment": "dates_for_filing", "family": "dates_for_filing"]
var sparseUpstream = snapshot
sparseUpstream.uscisCharts.removeValue(forKey: "2026-12")
let retained = locallyVerified.merging(sparseUpstream)
check(retained.uscisCharts["2026-12"]?["employment"] == "dates_for_filing", "a sparse GitHub refresh cannot erase the official Table B result")
let relaunched = try JSONDecoder().decode(FetchedBulletin.self, from: JSONEncoder().encode(FetchedBulletin(snapshot: retained, origin: .github, checkedAt: Date())))
check(relaunched.snapshot.merging(sparseUpstream).uscisCharts["2026-12"]?["employment"] == "dates_for_filing", "Table B survives persisted cache decoding and the next launch refresh")
sparseUpstream.uscisCharts["2026-12"] = ["family": "final_action"]
let partialRule = locallyVerified.merging(sparseUpstream)
check(partialRule.uscisCharts["2026-12"] == ["family": "final_action", "employment": "dates_for_filing"], "per-kind merge applies explicit corrections while retaining an omitted employment rule")
var mixedHistorical = locallyVerified
mixedHistorical.uscisCharts["2020-01"] = ["employment":"dates_for_filing"]
mixedHistorical.uscisChartExceptions = ["2020-01":["employment":["EB3":["ROW":"final_action"],"EW":["ROW":"final_action"]]]]
check(mixedHistorical.filingChart("2020-01", kind: "employment", category: "EB3") == "final_action" && mixedHistorical.filingChart("2020-01", kind: "employment", category: "EB3", country: "CN") == "dates_for_filing", "historical category/country exceptions do not close Table B for China")
check(mixedHistorical.merging(sparseUpstream).filingChart("2020-01", kind: "employment", category: "EB3") == "final_action", "a refresh with no exception metadata preserves saved category exceptions")
var newerOfficial = locallyVerified
newerOfficial.latest = "2027-01"; newerOfficial.months["2027-01"] = snapshot.months["2026-12"]
check(newerOfficial.merging(sparseUpstream).latest == "2027-01" && newerOfficial.merging(sparseUpstream).months["2027-01"] != nil, "a request started before official refresh cannot erase a newly discovered month")

actor OfficialFixturePages {
    let pages: [URL: String]
    var requested: [URL] = []
    init(_ pages: [URL: String]) { self.pages = pages }
    func read(_ url: URL) throws -> String { requested.append(url); guard let value = pages[url] else { throw URLError(.fileDoesNotExist) }; return value }
}
func officialMonthPage(_ month: String, _ name: String) -> String {
    func table(_ kind: String, _ value: String) -> String {
        let names = kind == "Family-Sponsored" ? ["F1","F2A","F2B","F3","F4"] : ["1st","2nd","3rd","4th","Other Workers","5th Unreserved"]
        return "<table><tr>" + [kind,"All Chargeability Areas Except Those Listed","CHINA-mainland born","INDIA","MEXICO","PHILIPPINES"].map { "<th>\($0)</th>" }.joined() + "</tr>" + names.map { "<tr><td>\($0)</td>" + Array(repeating: "<td>\(value)</td>", count: 5).joined() + "</tr>" }.joined() + "</table>"
    }
    return "<h1>Visa Bulletin For \(name)</h1><h2>A. FINAL ACTION DATES</h2>" + table("Family-Sponsored","01JAN22") + "<h2>B. DATES FOR FILING</h2>" + table("Family-Sponsored","C") + "<h2>A. FINAL ACTION DATES</h2>" + table("Employment-Based","22JAN22") + "<h2>B. DATES FOR FILING</h2>" + table("Employment-Based","01DEC23")
}
let januaryURL = URL(string: "https://travel.state.gov/content/travel/en/legal/visa-law0/visa-bulletin/2027/visa-bulletin-for-january-2027.html")!
let decemberURL = URL(string: "https://travel.state.gov/content/travel/en/legal/visa-law0/visa-bulletin/2027/visa-bulletin-for-december-2026.html")!
let officialIndex = "<a href='\(decemberURL)'>Current</a><a href='\(januaryURL)'>Upcoming</a>"
let officialPages = OfficialFixturePages([OfficialBulletinParser.indexURL: officialIndex, januaryURL: officialMonthPage("2027-01","January 2027"), decemberURL: officialMonthPage("2026-12","December 2026")])
let officialRepository = OfficialBulletinRepository()
let officialResult = try await officialRepository.refresh(current: snapshot, now: CaseClock.parse("2026-12-03T20:00:00Z")!) { url in try await officialPages.read(url) }
check(officialResult.latest == "2027-01" && officialResult.months["2026-12"] != nil && officialResult.months["2015-10"] == snapshot.months["2015-10"], "official refresh merges latest and current months without losing history")
check(officialResult.uscisCharts["2026-12"] == nil, "unavailable USCIS rule is left unconfirmed after DOS success")
let persistedOfficial = try JSONDecoder().decode(FetchedBulletin.self, from: JSONEncoder().encode(FetchedBulletin(snapshot: officialResult, origin: .official, checkedAt: Date())))
var laggingCloud = snapshot
laggingCloud.months["2026-12"]?["employment_a"]?["EB3"]?["CN"] = "1900-01-01"
let sharedTabs = persistedOfficial.snapshot.merging(laggingCloud)
check(sharedTabs.latest == "2027-01" && sharedTabs.months["2027-01"] == officialResult.months["2027-01"], "new official month survives relaunch and lagging R2 for every tab")
check(sharedTabs.months["2026-12"] == officialResult.months["2026-12"], "older R2 cannot roll back locally verified cutoff tables")
check(sharedTabs.history(kind: "employment", chart: "a", category: "EB3", country: "CN", through: "2027-01", limit: 12).last?.month == "2027-01", "History includes the latest official month before R2 catches up")
var futureCloud = laggingCloud
futureCloud.latest = "2027-02"; futureCloud.months["2027-02"] = snapshot.months["2026-12"]
check(sharedTabs.merging(futureCloud).latest == "2027-02" && sharedTabs.merging(futureCloud).months["2027-01"] == officialResult.months["2027-01"], "newer cloud months still appear while older locally verified months stay protected")
check(officialResult.historyMetadataHash == nil, "official parsing cannot retain an obsolete CDN metadata hash")
let requestedOfficial = await officialPages.requested
check(requestedOfficial.contains(januaryURL) && requestedOfficial.contains(decemberURL), "upcoming bulletin refresh also loads the actual current month")
let brokenOfficial = OfficialFixturePages([OfficialBulletinParser.indexURL: officialIndex, januaryURL: officialMonthPage("2027-01","January 2027"), decemberURL: "<html>Verify you are human</html>"])
await expectFailure("partial official refresh cannot return a partially merged snapshot") { _ = try await officialRepository.refresh(current: snapshot, now: CaseClock.parse("2026-12-03T20:00:00Z")!) { url in try await brokenOfficial.read(url) } }
check(snapshot.latest == "2026-12" && snapshot.months["2027-01"] == nil, "a failed official transaction leaves its input unchanged")
await expectFailure("cancellation cannot commit an official snapshot") { _ = try await officialRepository.refresh(current: snapshot) { _ in throw CancellationError() } }

let uscisDecemberURL = URL(string: "https://www.uscis.gov/filing-charts/december-2026")!
let datedOfficialPages = OfficialFixturePages([
    OfficialBulletinParser.indexURL: "<a href='\(decemberURL)'>Current</a>",
    decemberURL: officialMonthPage("2026-12", "December 2026"),
    OfficialBulletinParser.rulesURL: "<a href='\(uscisDecemberURL)'>December 2026 Filing Charts</a>",
    uscisDecemberURL: "<h1>December 2026 Filing Charts</h1><meta property='article:published_time' content='2026-11-27'>"
])
let datedOfficial = try await officialRepository.refresh(current: snapshot, now: CaseClock.parse("2026-12-03T20:00:00Z")!) { url in try await datedOfficialPages.read(url) }
check(datedOfficial.uscisPublishedOn("2026-12") == "2026-11-27" && datedOfficial.historyMetadata?.months["2026-12"]?.uscis?.sourceURL == uscisDecemberURL.absoluteString, "official refresh follows the observed USCIS monthly link and retains publication source")
let wrongMonthPages = OfficialFixturePages([
    OfficialBulletinParser.indexURL: "<a href='\(decemberURL)'>Current</a>",
    decemberURL: officialMonthPage("2026-12", "December 2026"),
    OfficialBulletinParser.rulesURL: "<a href='\(uscisDecemberURL)'>December 2026 Filing Charts</a>",
    uscisDecemberURL: "<h1>November 2026 Filing Charts</h1><meta property='article:published_time' content='2026-12-01'>"
])
let guardedOfficial = try await officialRepository.refresh(current: datedOfficial, now: CaseClock.parse("2026-12-03T20:00:00Z")!) { url in try await wrongMonthPages.read(url) }
let savedDatedOfficial = try JSONDecoder().decode(FetchedBulletin.self, from: JSONEncoder().encode(FetchedBulletin(snapshot: guardedOfficial, origin: .r2, checkedAt: Date())))
check(savedDatedOfficial.snapshot.merging(sparseUpstream).uscisPublishedOn("2026-12") == "2026-11-27", "a wrong-month page, cache round trip and sparse refresh cannot erase the verified USCIS date")

if CommandLine.arguments.contains("--live-r2") || CommandLine.arguments.contains("--downloaded-r2-manifest") {
    let expected = try JSONDecoder().decode(BulletinSnapshot.self, from: Data(contentsOf: root.appending(path: ".build/exports/visa-bulletins-complete.json")))
    let http: any PublicJSONTransport
    if CommandLine.arguments.contains("--downloaded-r2-manifest") {
        // Proxy-only CLI environments cannot resolve hosts via URLSession. Feed the
        // independently downloaded live manifest through the same repository checks.
        let data = try Data(contentsOf: root.appending(path: ".build/research/live-r2-manifest.json"))
        let liveManifest = try JSONDecoder().decode(BulletinManifest.self, from: data)
        var liveReplies: [String: FixtureTransport.Reply] = ["/v1/manifest.json": .init(data: data)]
        if let entry = liveManifest.historyMetadata { liveReplies["/" + entry.key] = .init(data: try Data(contentsOf: root.appending(path: ".build/research/live-r2-history.json"))) }
        http = FixtureTransport(liveReplies)
    } else { http = HTTPClient() }
    let published = try await LiveBulletinRepository(http: http).refresh(current: expected)
    check(published.origin == .r2, "app repository accepts the published R2 manifest without GitHub fallback")
    check(published.snapshot.months == expected.months && published.snapshot.uscisCharts == expected.uscisCharts, "live R2 preserves all historical cutoffs and the 135 official monthly filing rules")
    check(published.snapshot.uscisChartExceptions == expected.uscisChartExceptions, "live R2 category/country exception metadata reaches the native model")
    check(published.snapshot.months.keys.allSatisfy { published.snapshot.uscisPublishedOn($0).flatMap(CalendarDate.parse) != nil }, "every live R2 monthly record exposes the USCIS publication date used by History")
    check(published.snapshot.filingChart("2026-12", kind: "employment", category: "EB3", country: "CN") == "dates_for_filing", "live December 2026 China EB3 uses Table B")
    let restored = try JSONDecoder().decode(FetchedBulletin.self, from: JSONEncoder().encode(published))
    check(restored.snapshot.merging(sparseUpstream).filingChart("2026-12", kind: "employment", category: "EB3", country: "CN") == "dates_for_filing", "live R2 rule survives a persisted-cache round trip and sparse later refresh")
}

actor RefreshGate {
    private var waiter: CheckedContinuation<Void, Never>?
    private var opened = false
    func wait() async { if !opened { await withCheckedContinuation { waiter = $0 } } }
    func open() { opened = true; waiter?.resume(); waiter = nil }
}
let operation = OfficialRefreshOperation()
let gate = RefreshGate()
var started = false
var survivedPresentation = false
let viewTask = Task { @MainActor in
    await operation.run {
        started = true
        await gate.wait()
        survivedPresentation = !Task.isCancelled
    }
}
while !started { await Task.yield() }
viewTask.cancel() // Simulate SwiftUI cancelling .refreshable as its sheet appears.
await gate.open()
await viewTask.value
check(survivedPresentation, "presenting the verification sheet cannot cancel the store-owned official refresh")
var cancellableStarted = false
var userCancelled = false
let closeTask = Task { @MainActor in
    await operation.run {
        cancellableStarted = true
        do { try await Task.sleep(for: .seconds(60)) }
        catch is CancellationError { userCancelled = true }
        catch { }
    }
}
while !cancellableStarted { await Task.yield() }
operation.cancel()
await closeTask.value
check(userCancelled, "explicit user Close still cancels an official refresh")
