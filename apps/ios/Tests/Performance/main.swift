import Foundation

// Test-only synthetic records. This executable never links into the application.
let events: [JSONValue] = (0..<4).map { index in
    .object(["eventId": .string("performance-\(index)"), "eventCode": .string(index == 0 ? "IAF" : "FTA0"), "createdAtTimestamp": .string("2026-11-\(10 + index)T18:00:00.321Z")])
}
let record = CaseRecord(accountID: UUID(), payload: .object(["data": .object([
    "receiptNumber": .string("TST0000000000"), "formType": .string("I-765"),
    "submissionTimestamp": .string("2026-11-02T00:00:00.000Z"),
    "updatedAtTimestamp": .string("2026-11-23T12:34:56.123Z"), "events": .array(events)
])]), fetchedAt: Date())
let bulletin = try JSONDecoder().decode(BulletinSnapshot.self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
var checksum = 0
@MainActor func measure(_ name: String, iterations: Int, budget: Double, _ work: () -> Int) {
    let start = ProcessInfo.processInfo.systemUptime
    for _ in 0..<iterations { checksum &+= work() }
    let milliseconds = (ProcessInfo.processInfo.systemUptime - start) * 1000 / Double(iterations)
    print(String(format: "%@: %.3f ms/pass (%d passes)", name, milliseconds, iterations))
    // Generous CPU-work guard, not a claim about device FPS or navigation latency.
    precondition(milliseconds < budget, "\(name) exceeded the \(budget) ms computation budget")
}
measure("case presentation + repeated visible fields", iterations: 5, budget: 50) {
    let p = CasePresentation(record: record)
    var result = p.headline.count + p.symbol.count + p.stageTitle.count + p.summary.count
    for _ in 0..<5 { result += p.phase.rawValue + p.tone.rawValue.count }
    result += p.timeline.count + p.flags.count + (p.elapsedDays(now: CalendarDate.parse("2026-12-03")!, todayTimeZone: TimeZone(secondsFromGMT: 0)!) ?? 0)
    return result
}
measure("all-history dates and monthly movement", iterations: 5, budget: 30) {
    let points = bulletin.history(kind: "employment", chart: "a", category: "EB3", country: "CN", through: bulletin.latest, limit: 1000)
    var result = points.count
    for month in bulletin.months.keys.sorted() {
        let current = bulletin.cutoff(month, kind: "employment", chart: "a", category: "EB3", country: "CN")
        let previous = bulletin.cutoff(CalendarDate.previousMonth(month), kind: "employment", chart: "a", category: "EB3", country: "CN")
        result += CalendarDate.days(from: previous ?? "", to: current ?? "") ?? 0
    }
    return result
}
print("Checksum: \(checksum)")
