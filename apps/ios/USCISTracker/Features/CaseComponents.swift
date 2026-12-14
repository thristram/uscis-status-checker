import SwiftUI

extension CaseTone {
    var color: Color { switch self { case .blue: .blue; case .purple: .purple; case .amber: .orange; case .green: .green; case .red: .red; case .gray: .secondary } }
}
extension CasePresentation {
    var stageColor: Color { needsAttention ? .yellow : stageTitle.contains("Denied") ? .red : phase == .decision ? .green : .blue }
}
struct CaseStageIcon: View {
    let insight: CasePresentation
    @ScaledMetric(relativeTo: .body) var size: CGFloat = 44
    var body: some View {
        CaseCardIcon(symbol: insight.symbol, color: insight.stageColor, size: size)
            .accessibilityLabel(uiString(insight.stageTitle))
    }
}
struct ReceiptText: View {
    let value: String
    let hide: Bool
    var body: some View {
        Text(receipt(value, hide)).font(.system(.subheadline, design: .monospaced)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            .contextMenu { Button("Copy full receipt number", systemImage: "doc.on.doc") { UIPasteboard.general.string = value } }
    }
}
struct CaseProgress: View {
    let insight: CasePresentation
    private var active: Color { insight.stageColor }
    var body: some View {
        CaseCardProgress(phase: insight.phase.rawValue, color: active, attention: insight.needsAttention)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(uiString("Recorded stage")): \(uiString(insight.phase.title)). \(uiString(insight.needsAttention ? "Attention needed" : "Not a completion estimate"))")
    }
}

// Native surfaces use the approved widget content without duplicating its spacing.
struct NativeCaseStatusCard<Footer: View>: View {
    let record: CaseRecord
    let insight: CasePresentation
    let hide: Bool
    var hasFooter = false
    var onCopyReceipt: (() -> Void)? = nil
    @ViewBuilder let footer: Footer
    @AppStorage("caseTimeZone") private var timeZone = "local"
    @Environment(\.locale) private var locale
    var body: some View {
        let received = String(insight.filing.1.prefix(10))
        let elapsed = WidgetCalendar.elapsed(received, now: Date(), timeZone: timeZone).map { String($0) + " " + CaseCardStrings.text("Days", locale: locale) }
        VStack(alignment: .leading, spacing: 0) {
            CaseStatusWidgetContent(form: record.form, receipt: receipt(record.receipt, hide), status: uiString(insight.headline),
                                    symbol: insight.symbol, color: insight.stageColor, phase: insight.phase.rawValue,
                                    attention: insight.needsAttention, elapsed: elapsed,
                                    filed: CaseCardStrings.dateFact("Filed", date: WidgetCalendar.day(received), zone: TimeZone(secondsFromGMT: 0)!, locale: locale),
                                    updated: CaseCardStrings.dateFact("Updated", date: insight.updatedDate, zone: CaseDateDisplay.zone(timeZone), locale: locale),
                                    compact: true, onCopyReceipt: onCopyReceipt) { EmptyView() }
                .padding(.horizontal, 24).padding(.vertical, 18)
            if hasFooter { Divider().padding(.horizontal, 24); footer.padding(.horizontal, 24) }
        }.frame(maxWidth: .infinity, alignment: .leading)
            .background(TrackerStyle.card, in: RoundedRectangle(cornerRadius: 32))
    }
}

enum CaseDateDisplay {
    static let zoneIDs = ["local", "UTC", "America/Los_Angeles", "America/Denver", "America/Chicago", "America/New_York", "America/Anchorage", "Pacific/Honolulu", "America/Puerto_Rico", "Pacific/Guam", "Pacific/Pago_Pago"]
    static func zone(_ id: String) -> TimeZone { id == "local" ? .current : TimeZone(identifier: id) ?? .current }
    static var preference: String { UserDefaults.standard.string(forKey: "caseTimeZone") ?? "local" }
    static var displayLocale: Locale {
        let language = UserDefaults.standard.string(forKey: "language") ?? "system"
        var components = Locale.Components(identifier: language == "system" ? Locale.current.identifier : language)
        components.hourCycle = .zeroToTwentyThree
        return Locale(components: components)
    }
    static func text(_ date: Date?, zone id: String? = nil, time: Bool = true) -> String {
        guard let date else { return uiString("Not provided") }
        var format = Date.FormatStyle.dateTime.year().month(.abbreviated).day()
        if time { format = format.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits) }
        format.locale = displayLocale; format.timeZone = zone(id ?? preference)
        return date.formatted(format)
    }
    static func clock(_ date: Date) -> String {
        var format = Date.FormatStyle.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)
        format.locale = displayLocale; format.timeZone = zone(preference)
        return date.formatted(format)
    }
    static func value(_ raw: String, zone id: String? = nil, time: Bool = true) -> String {
        guard let date = CaseClock.parse(raw) else { return raw.isEmpty ? uiString("Not provided") : raw }
        return text(date, zone: raw.count == 10 ? "UTC" : id, time: time && raw.count != 10)
    }
    static func compactEvent(_ raw: String, zone id: String, time: Bool) -> String {
        guard let date = CaseClock.parse(raw) else { return raw.isEmpty ? uiString("Not provided") : raw }
        var day = Date.FormatStyle.dateTime.month(.abbreviated).day()
        day.locale = displayLocale; day.timeZone = zone(raw.count == 10 ? "UTC" : id)
        guard time && raw.count != 10 else { return date.formatted(day) }
        var clock = Date.FormatStyle.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)
        clock.locale = displayLocale; clock.timeZone = zone(id)
        return date.formatted(day) + ", " + date.formatted(clock)
    }
    static func zoneLabel(_ id: String) -> String { id == "local" ? uiString("Local time") : id.replacingOccurrences(of: "America/", with: "").replacingOccurrences(of: "Pacific/", with: "").replacingOccurrences(of: "_", with: " ") }
}
