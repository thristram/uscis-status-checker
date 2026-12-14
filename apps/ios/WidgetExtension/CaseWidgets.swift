import WidgetKit
import SwiftUI
import AppIntents

enum SmallCaseWidgetMode: String, AppEnum {
    case elapsed, countdown
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Display"
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [.elapsed: "Days Since Filing", .countdown: "Countdown"]
}
enum MediumCaseWidgetMode: String, AppEnum {
    case elapsed, countdown, status
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Display"
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [.elapsed: "Days Since Filing", .countdown: "Countdown", .status: "Case Status"]
}
enum LargeCaseWidgetMode: String, AppEnum {
    case status, all
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Display"
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [.status: "Case Status", .all: "All Cases"]
}
struct TrackedCaseEntity: AppEntity {
    let id: String
    let form: String
    let receipt: String
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Case"
    static let defaultQuery = TrackedCaseQuery()
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(form)", subtitle: "\(receipt)") }
}
struct TrackedCaseQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [TrackedCaseEntity] { values().filter { identifiers.contains($0.id) } }
    func suggestedEntities() async throws -> [TrackedCaseEntity] { values() }
    func defaultResult() async -> TrackedCaseEntity? { values().first }
    private func values() -> [TrackedCaseEntity] { let snapshot = WidgetSnapshotStore.read(); return snapshot.cases.map { TrackedCaseEntity(id: $0.id, form: $0.form, receipt: snapshot.hideReceipt ? String($0.receipt.prefix(5)) + "••••" + $0.receipt.suffix(4) : $0.receipt) } }
}
struct TrackedAccountEntity: AppEntity {
    let id: String
    let name: String
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Account"
    static let defaultQuery = TrackedAccountQuery()
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}
struct TrackedAccountQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [TrackedAccountEntity] { values().filter { identifiers.contains($0.id) } }
    func suggestedEntities() async throws -> [TrackedAccountEntity] { values() }
    func defaultResult() async -> TrackedAccountEntity? { values().first }
    private func values() -> [TrackedAccountEntity] { [TrackedAccountEntity(id: "all", name: "All Accounts")] + WidgetSnapshotStore.read().accounts.map { TrackedAccountEntity(id: $0.id, name: $0.name) } }
}
struct CaseWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Configure Case Widget"
    static let description = IntentDescription("Choose a case or account, display mode and countdown target.")
    @Parameter(title: "Display", default: .elapsed) var smallDisplay: SmallCaseWidgetMode
    @Parameter(title: "Display", default: .elapsed) var mediumDisplay: MediumCaseWidgetMode
    @Parameter(title: "Display", default: .status) var largeDisplay: LargeCaseWidgetMode
    @Parameter(title: "Case") var selectedCase: TrackedCaseEntity?
    @Parameter(title: "Account") var account: TrackedAccountEntity?
    @Parameter(title: "Days After Receive Date", default: 180) var targetDays: Int
    @Parameter(title: "Show Applicant Name", default: true) var showName: Bool
    static var parameterSummary: some ParameterSummary {
        Switch(.widgetFamily) {
            Case([.systemSmall, .accessoryInline, .accessoryCircular, .accessoryRectangular]) {
                Switch(\.$smallDisplay) {
                    Case(.countdown) { Summary("\(\.$smallDisplay) for \(\.$selectedCase)") { \.$targetDays } }
                    DefaultCase { Summary("\(\.$smallDisplay) for \(\.$selectedCase)") }
                }
            }
            Case(.systemMedium) {
                Switch(\.$mediumDisplay) {
                    Case(.countdown) { Summary("\(\.$mediumDisplay) for \(\.$selectedCase)") { \.$targetDays } }
                    Case(.status) { Summary("\(\.$mediumDisplay) for \(\.$selectedCase)") }
                    DefaultCase { Summary("\(\.$mediumDisplay) for \(\.$selectedCase)") }
                }
            }
            Case(.systemLarge) {
                Switch(\.$largeDisplay) {
                    Case(.all) { Summary("\(\.$largeDisplay) from \(\.$account)") }
                    DefaultCase { Summary("\(\.$largeDisplay) for \(\.$selectedCase)") }
                }
            }
            DefaultCase { Summary("All Cases from \(\.$account)") }
        }
    }
    func mode(for size: WidgetLayoutSize) -> WidgetDisplayMode {
        switch size {
        case .small: smallDisplay == .countdown ? .countdown : .elapsed
        case .medium: mediumDisplay == .status ? .status : mediumDisplay == .countdown ? .countdown : .elapsed
        case .large: largeDisplay == .all ? .all : .statusWithDescription
        case .extraLarge: .all
        }
    }
}

struct CaseWidgetEntry: TimelineEntry {
    let date: Date
    let configuration: CaseWidgetIntent
    let snapshot: WidgetSnapshot
}
struct CaseWidgetProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> CaseWidgetEntry { CaseWidgetEntry(date: Date(), configuration: CaseWidgetIntent(), snapshot: .empty) }
    func snapshot(for configuration: CaseWidgetIntent, in context: Context) async -> CaseWidgetEntry { CaseWidgetEntry(date: Date(), configuration: configuration, snapshot: WidgetSnapshotStore.read()) }
    func timeline(for configuration: CaseWidgetIntent, in context: Context) async -> Timeline<CaseWidgetEntry> {
        let now = Date(), saved = WidgetSnapshotStore.read()
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = saved.timeZone == "local" ? .current : TimeZone(identifier: saved.timeZone) ?? .current
        let next = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(3600)
        return Timeline(entries: [CaseWidgetEntry(date: now, configuration: configuration, snapshot: saved), CaseWidgetEntry(date: next, configuration: configuration, snapshot: saved)], policy: .after(next))
    }
}
struct CaseWidgetView: View {
    let entry: CaseWidgetEntry
    @Environment(\.widgetFamily) private var family
    private var size: WidgetLayoutSize {
        if #available(iOS 27.0, *), family == .systemExtraLargePortrait { return .extraLarge }
        switch family { case .systemSmall: return .small; case .systemMedium: return .medium; case .systemLarge: return .large; case .systemExtraLarge: return .extraLarge; default: return .small }
    }
    private var mode: WidgetDisplayMode { entry.configuration.mode(for: size) }
    private var records: [WidgetCase] {
        if mode == .all { return entry.snapshot.cases.filter { entry.configuration.account == nil || entry.configuration.account?.id == "all" || $0.accountID == entry.configuration.account?.id } }
        if let id = entry.configuration.selectedCase?.id { return entry.snapshot.cases.filter { $0.id == id } }
        return []
    }
    private var isAccessory: Bool { [.accessoryInline, .accessoryCircular, .accessoryRectangular].contains(family) }
    private var locale: Locale { Locale(identifier: entry.snapshot.language == "system" ? Locale.current.identifier : entry.snapshot.language) }
    private var isCalendar: Bool { mode == .elapsed || mode == .countdown }
    var body: some View {
        Group {
            if let record = records.first {
                if isAccessory { accessory(record).padding(4) }
                else if isCalendar { calendarTile(record) }
                else if mode == .all {
                    ViewThatFits(in: .vertical) {
                        allCases(compact: size == .large && records.count >= 3)
                        allCases(compact: true)
                    }.padding(.horizontal, 24).padding(.vertical, 4)
                }
                else {
                    ViewThatFits(in: .vertical) {
                        summary(record, compact: false, descriptionSize: 15)
                        summary(record, compact: false, descriptionSize: 14)
                        summary(record, compact: true, descriptionSize: 13)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(.horizontal, 24).padding(.vertical, 18)
                }
            } else { empty.padding(16) }
        }
        .containerBackground(for: .widget) { isCalendar && !isAccessory ? Color(white: 0.97) : Color(uiColor: .secondarySystemGroupedBackground) }
        .widgetURL(mode == .all ? allCasesURL : records.first.flatMap(caseURL))
        .privacySensitive()
        .environment(\.locale, locale)
    }
    private var empty: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(LocalizedStringKey(entry.snapshot.cases.isEmpty ? "No Synced Cases" : mode == .all ? "No Cases for This Account" : entry.configuration.selectedCase == nil ? "Choose a Case" : "Case Not Available"), systemImage: "tray").font(.headline)
            if !isAccessory { Text("Sync your cases in the app, then edit this widget on the Home Screen.").font(.caption).foregroundStyle(.secondary) }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    private func calendarTile(_ record: WidgetCase) -> some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                Text(record.form + " · " + label(record))
                    .font(.system(size: size == .small ? 14 : 16, weight: .bold)).foregroundStyle(.white)
                    .lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center)
                    .padding(.horizontal, 8).frame(maxWidth: .infinity).frame(height: geometry.size.height * 0.24).background(.orange.gradient)
                VStack(spacing: 0) {
                    Text(number(record)).font(.system(size: geometry.size.height * 0.54, weight: .bold, design: .rounded))
                        .foregroundStyle(.black).monospacedDigit().lineLimit(1).minimumScaleFactor(0.45)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    Text(calendarDate(record)).font(.system(size: size == .small ? 11 : 13)).foregroundStyle(.gray)
                        .lineLimit(1).minimumScaleFactor(0.7).padding(.bottom, 12)
                }.padding(.horizontal, 10).background {
                    Canvas { context, canvas in
                        var lines = Path()
                        for x in stride(from: CGFloat(0), to: canvas.width, by: 8) { lines.move(to: CGPoint(x: x, y: 0)); lines.addLine(to: CGPoint(x: x, y: canvas.height)) }
                        for y in stride(from: CGFloat(0), to: canvas.height, by: 8) { lines.move(to: CGPoint(x: 0, y: y)); lines.addLine(to: CGPoint(x: canvas.width, y: y)) }
                        context.stroke(lines, with: .color(.gray.opacity(0.07)), lineWidth: 0.5)
                    }
                }
            }
        }
    }
    @ViewBuilder private func summary(_ record: WidgetCase, compact: Bool, descriptionSize: CGFloat, showsDates: Bool = true, showsProgress: Bool = true) -> some View {
        if let phase = record.phase {
            let zone = entry.snapshot.timeZone == "local" ? TimeZone.current : TimeZone(identifier: entry.snapshot.timeZone) ?? .current
            let elapsed = WidgetCalendar.elapsed(record.received, now: entry.date, timeZone: entry.snapshot.timeZone).map { String($0) + " " + localized("Days") }
            CaseStatusWidgetContent(form: record.form, receipt: displayReceipt(record.receipt), status: record.status,
                                    symbol: record.symbol ?? "doc.text.fill", color: tone(record), phase: phase, attention: record.tone == "yellow",
                                    elapsed: elapsed,
                                    filed: CaseCardStrings.dateFact("Filed", date: WidgetCalendar.day(record.received), zone: TimeZone(secondsFromGMT: 0)!, locale: locale),
                                    updated: CaseCardStrings.dateFact("Updated", date: record.updated, zone: zone, locale: locale),
                                    compact: compact, hasDescription: mode == .statusWithDescription, showsDates: showsDates, showsProgress: showsProgress) {
                Text(displayStatus(record.officialDescription ?? localized("Not provided"), record: record))
                    .font(.system(size: descriptionSize)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true).padding(.top, compact ? 4 : 8)
            }.frame(maxWidth: .infinity, alignment: .topLeading)
        } else { Text("Open the app to update this widget.").font(.subheadline) }
    }
    private func allCases(compact: Bool) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(records.prefix(size.caseLimit).enumerated()), id: \.element.id) { index, record in
                Link(destination: caseURL(record)!) {
                    summary(record, compact: compact, descriptionSize: 14, showsDates: false, showsProgress: false)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                }.buttonStyle(.plain)
                if index < min(records.count, size.caseLimit) - 1 { Divider() }
            }
            Divider()
            Link(destination: allCasesURL!) {
                Text("See All").font(.system(size: 14, weight: .semibold)).foregroundStyle(.blue)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12)
            }.buttonStyle(.plain)
        }
    }
    private func accessory(_ record: WidgetCase) -> some View {
        VStack(spacing: 1) {
            Text(record.form).font(.caption2)
            Text(number(record)).font(.title2.bold()).minimumScaleFactor(0.6)
            if family != .accessoryInline { Text(label(record)).font(.caption2).lineLimit(2) }
        }
    }
    private func number(_ record: WidgetCase) -> String {
        guard let elapsed = WidgetCalendar.elapsed(record.received, now: entry.date, timeZone: entry.snapshot.timeZone) else { return "—" }
        return String(mode == .countdown ? abs(max(1, min(3650, entry.configuration.targetDays)) - elapsed) : elapsed)
    }
    private func label(_ record: WidgetCase) -> String {
        if mode == .elapsed { return localized("Days Since Filing") }
        guard let elapsed = WidgetCalendar.elapsed(record.received, now: entry.date, timeZone: entry.snapshot.timeZone) else { return localized("Days to Target") }
        let remaining = max(1, min(3650, entry.configuration.targetDays)) - elapsed
        return localized(remaining < 0 ? "Days Past Target" : remaining == 0 ? "Target Reached Today" : "Days to Target")
    }
    private func calendarDate(_ record: WidgetCase) -> String {
        let date = mode == .elapsed ? WidgetCalendar.day(record.received) : WidgetCalendar.target(record.received, days: entry.configuration.targetDays)
        var format = Date.FormatStyle.dateTime.month(.abbreviated).day().year()
        format.locale = locale; format.timeZone = TimeZone(secondsFromGMT: 0)!
        let value = date.map { $0.formatted(format) } ?? localized("Not provided")
        return localized(mode == .elapsed ? "Since" : "Target:") + " " + value
    }
    private func localized(_ key: String) -> String { CaseCardStrings.text(key, locale: locale) }
    private func displayReceipt(_ value: String) -> String { entry.snapshot.hideReceipt ? String(value.prefix(5)) + "••••" + value.suffix(4) : value }
    private func displayStatus(_ text: String, record: WidgetCase) -> String { entry.snapshot.hideReceipt ? text.replacingOccurrences(of: record.receipt, with: displayReceipt(record.receipt)) : text }
    private func tone(_ record: WidgetCase) -> Color { (CaseCardColor(rawValue: record.tone) ?? .blue).value }
    private func caseURL(_ record: WidgetCase) -> URL? { var url = URLComponents(); url.scheme = "uscistracker"; url.host = "case"; url.path = "/" + record.id; return url.url }
    private var allCasesURL: URL? { var url = URLComponents(); url.scheme = "uscistracker"; url.host = "cases"; if let id = entry.configuration.account?.id, id != "all" { url.queryItems = [URLQueryItem(name: "account", value: id)] }; return url.url }
}
@main struct USCISCaseWidget: Widget {
    let kind = "USCISCaseWidget"
    private var families: [WidgetFamily] {
        var values: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge, .accessoryInline, .accessoryCircular, .accessoryRectangular]
        if #available(iOS 27.0, *) { values.append(.systemExtraLargePortrait) }
        return values
    }
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: CaseWidgetIntent.self, provider: CaseWidgetProvider()) { entry in CaseWidgetView(entry: entry) }
            .configurationDisplayName("Case Progress")
            .description("Case status, days since filing, countdowns and accounts. Configure here after adding the widget.")
            .supportedFamilies(families)
            .contentMarginsDisabled()
    }
}
