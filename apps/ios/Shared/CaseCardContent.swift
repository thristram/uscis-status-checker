#if canImport(SwiftUI)
import SwiftUI

// Presentation only. Shared by the native case screens and WidgetKit; no session,
// networking or raw USCIS data is available to these components.
enum CaseCardColor: String {
    case blue, green, red, yellow
    var value: Color { switch self { case .blue: .blue; case .green: .green; case .red: .red; case .yellow: .yellow } }
}
enum CaseCardSurface {
    static var background: Color {
#if os(iOS)
        Color(uiColor: .secondarySystemGroupedBackground)
#else
        .white
#endif
    }
}
enum CaseCardStrings {
    static func text(_ key: String, locale: Locale) -> String {
        let resource = locale.identifier.hasPrefix("zh") ? "zh-Hans" : "en"
        guard let path = Bundle.main.path(forResource: resource, ofType: "lproj"), let bundle = Bundle(path: path) else { return key }
        return bundle.localizedString(forKey: key, value: key, table: nil)
    }
    static func dateFact(_ label: String, date: Date?, zone: TimeZone, locale: Locale) -> AttributedString {
        var result = AttributedString(text(label, locale: locale) + ": ")
        var format = Date.FormatStyle.dateTime.month(.abbreviated).day().year()
        format.locale = locale; format.timeZone = zone
        var value = AttributedString(date.map { $0.formatted(format) } ?? text("Not provided", locale: locale))
        value.inlinePresentationIntent = .stronglyEmphasized; value.foregroundColor = .primary
        result += value
        return result
    }
    static func dates(received: String, updated: Date?, now: Date, timeZone: String, locale: Locale, updatedFallback: String = "") -> AttributedString {
        var result = AttributedString()
        func append(_ text: String, emphasis: Bool = false) {
            var value = AttributedString(text)
            if emphasis { value.inlinePresentationIntent = .stronglyEmphasized; value.foregroundColor = .primary }
            result += value
        }
        func date(_ value: Date, zone: TimeZone) -> String {
            var format = Date.FormatStyle.dateTime.month(.abbreviated).day().year(); format.locale = locale; format.timeZone = zone
            return value.formatted(format)
        }
        append(text("Filed", locale: locale) + " ")
        if let filed = WidgetCalendar.day(received), let days = WidgetCalendar.elapsed(received, now: now, timeZone: timeZone) {
            append(String(days), emphasis: true); append(" " + text("days ago on", locale: locale) + " ")
            append(date(filed, zone: TimeZone(secondsFromGMT: 0)!), emphasis: true)
        } else { append(text("Not provided", locale: locale)) }
        append(", " + text("Last updated on", locale: locale) + " ")
        let zone = timeZone == "local" ? TimeZone.current : TimeZone(identifier: timeZone) ?? .current
        if let updated { append(date(updated, zone: zone), emphasis: true) }
        else { append(updatedFallback.isEmpty ? text("Not provided", locale: locale) : updatedFallback) }
        return result
    }
}
struct CaseCardMetrics {
    var compact = false
    var widget = false
    var title: Font { widget ? .system(size: compact ? 17 : 18, weight: .semibold) : .headline.weight(.semibold) }
    var subtitle: Font { widget ? .system(size: compact ? 14 : 15) : .subheadline }
    var date: Font { widget ? .system(size: compact ? 11 : 12) : .footnote }
    var icon: CGFloat { widget ? (compact ? 36 : 40) : 44 }
    var gap: CGFloat { widget ? 9 : 12 }
    var inset: CGFloat { widget ? (compact ? 6 : 8) : 16 }
}
struct CaseCardIcon: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 44
    var body: some View {
        Image(systemName: symbol).font(.system(size: size * 0.48, weight: .semibold))
            .foregroundStyle(color).frame(width: size, height: size)
            .background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: size / 4))
    }
}
struct CaseCardProgress: View {
    let phase: Int
    let color: Color
    let attention: Bool
    var compact = false
    var widget = false
    @Environment(\.locale) private var locale
    private var current: Int { max(0, min(4, phase)) }
    var body: some View {
        GeometryReader { geometry in
            let inset: CGFloat = widget ? 9 : 8
            let centerY: CGFloat = widget ? 10 : 9
            let width = max(0, geometry.size.width - inset * 2)
            ZStack(alignment: .topLeading) {
                Capsule().fill(.quaternary).frame(width: width, height: widget ? 8 : 3).position(x: geometry.size.width / 2, y: centerY)
                Capsule().fill(color).frame(width: width * CGFloat(current) / 4, height: widget ? 8 : 3).position(x: inset + width * CGFloat(current) / 8, y: centerY)
                ForEach(0..<5, id: \.self) { index in
                    let x = inset + width * CGFloat(index) / 4
                    let filled = index < current || (index == 4 && current == 4 && color == .green)
                    Group {
                        if index == current && attention { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(color).font(widget ? .system(size: 19) : .body) }
                        else if widget {
                            let active = index == current && !filled
                            Circle().fill(active ? Color.clear : filled ? color : Color.secondary.opacity(0.35))
                                .background { if active { Circle().fill(.background) } }
                                .overlay(Circle().stroke(active ? Color.primary : .clear, lineWidth: 4))
                                .frame(width: active ? 17 : 10, height: active ? 17 : 10)
                        } else {
                            Circle().fill(filled ? color : CaseCardSurface.background)
                                .overlay(Circle().stroke(index == current || filled ? color : Color.secondary.opacity(0.4), lineWidth: 3))
                                .frame(width: 12, height: 12)
                        }
                    }.position(x: x, y: centerY)
                    Text(CaseCardStrings.text(["Filed", "Checks", "Interview", "Review", "Decision"][index], locale: locale))
                        .font(widget ? .system(size: compact ? 11 : 12) : .footnote).lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(index == current ? color : .secondary)
                        .frame(width: geometry.size.width / 5, alignment: index == 0 ? .leading : index == 4 ? .trailing : .center)
                        .position(x: index == 0 ? geometry.size.width / 10 : index == 4 ? geometry.size.width * 0.9 : x, y: widget ? (compact ? 29 : 31) : 36)
                }
            }
        }.frame(height: widget ? (compact ? 36 : 40) : 52)
    }
}
struct CaseSummaryContent<Footer: View>: View {
    let title: String
    let subtitle: String
    let symbol: String
    let color: Color
    let phase: Int
    let attention: Bool
    let dates: AttributedString
    var compact = false
    var widget = false
    var hasFooter = true
    @ViewBuilder let footer: Footer
    private var metrics: CaseCardMetrics { CaseCardMetrics(compact: compact, widget: widget) }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: metrics.gap) {
                CaseCardIcon(symbol: symbol, color: color, size: metrics.icon)
                VStack(alignment: .leading, spacing: widget ? (compact ? 2 : 3) : 4) {
                    Text(title).font(metrics.title).foregroundStyle(.primary).fixedSize(horizontal: false, vertical: true)
                    Text(subtitle).font(metrics.subtitle).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(.top, widget ? 0 : 16).padding(.bottom, metrics.inset)
            CaseCardProgress(phase: phase, color: color, attention: attention, compact: compact, widget: widget).padding(.bottom, widget ? (compact ? 2 : 4) : 14)
            Divider()
            Text(dates).font(metrics.date).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, widget ? (compact ? 4 : 6) : 12)
            if hasFooter { Divider(); footer }
        }
    }
}
// Approved case-status presentation, shared by widgets and the native case cards.
struct CaseStatusWidgetContent<Description: View>: View {
    let form: String
    let receipt: String
    let status: String
    let symbol: String
    let color: Color
    let phase: Int
    let attention: Bool
    let elapsed: String?
    let filed: AttributedString
    let updated: AttributedString
    var compact = false
    var hasDescription = false
    var showsDates = true
    var showsProgress = true
    var onCopyReceipt: (() -> Void)? = nil
    @ViewBuilder let description: Description
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: symbol).font(.system(size: compact ? 26 : 28, weight: .semibold))
                    .foregroundStyle(color).frame(width: compact ? 52 : 56, height: compact ? 52 : 56)
                    .background(color.opacity(0.14), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    if let onCopyReceipt {
                        HStack(spacing: 6) {
                            Text(receipt).font(.system(size: compact ? 12 : 13, weight: .medium)).foregroundStyle(.secondary).lineLimit(1)
                            Button(action: onCopyReceipt) {
                                Image(systemName: "square.on.square").font(.system(size: 13)).foregroundStyle(.secondary).frame(width: 24, height: 24)
                            }.buttonStyle(.plain).accessibilityLabel("Copy full receipt number")
                        }
                    } else {
                        Text(receipt).font(.system(size: compact ? 12 : 13, weight: .medium))
                            .foregroundStyle(.secondary).lineLimit(1)
                    }
                    HStack(alignment: .center, spacing: 8) {
                        Text(form).font(.system(size: compact ? 26 : 28, weight: .bold)).tracking(-0.5).foregroundStyle(.primary).lineLimit(1)
                        if let elapsed {
                            Text(elapsed).font(.system(size: 12, weight: .semibold)).foregroundStyle(color)
                                .padding(.horizontal, 9).padding(.vertical, 4).background(color.opacity(0.12), in: Capsule()).fixedSize()
                        }
                    }
                    Text(status).font(.system(size: compact ? 13 : 14)).foregroundStyle(.secondary)
                        .lineLimit(1).minimumScaleFactor(0.85)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(.bottom, compact ? 8 : 14)
            if showsProgress { CaseCardProgress(phase: phase, color: color, attention: attention, compact: compact, widget: true) }
            if showsDates {
                HStack(alignment: .top, spacing: 12) {
                    Text(filed).frame(maxWidth: .infinity, alignment: .leading)
                    Text(updated).frame(maxWidth: .infinity, alignment: .trailing).multilineTextAlignment(.trailing)
                }.font(.system(size: compact ? 11 : 12)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true).padding(.top, compact ? 20 : 24)
            }
            if hasDescription { Divider().padding(.top, compact ? 12 : 16); description }
        }
    }
}
struct CaseListItemContent: View {
    let form: String
    let receipt: String
    let applicant: String
    let status: String
    let symbol: String
    let color: Color
    var receiveDate: String? = nil
    var pinned = false
    var compact = false
    var widget = false
    var copyReceipt: (() -> Void)? = nil
    private var metrics: CaseCardMetrics { CaseCardMetrics(compact: compact, widget: widget) }
    var body: some View {
        VStack(alignment: .leading, spacing: widget ? 5 : 14) {
            HStack(spacing: widget ? metrics.gap : 10) {
                CaseCardIcon(symbol: symbol, color: color, size: metrics.icon)
                VStack(alignment: .leading, spacing: 3) {
                    Text(form).font(metrics.title).foregroundStyle(.primary)
                    // WidgetKit cannot host context menus, including an empty menu.
                    // Only attach the native app's copy interaction when it exists.
                    if let copyReceipt, !widget {
                        receiptLabel.contextMenu { Button("Copy full receipt number", systemImage: "doc.on.doc", action: copyReceipt) }
                    } else { receiptLabel }
                }.frame(maxWidth: .infinity, alignment: .leading)
                if pinned { Image(systemName: "pin.fill").font(.footnote).foregroundStyle(.tertiary) }
                if !widget { Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)).foregroundStyle(.tertiary) }
            }
            Divider()
            HStack(alignment: .top, spacing: 10) {
                Text(status).font(widget ? metrics.subtitle : .subheadline.weight(.medium))
                    .foregroundStyle(widget ? Color.primary : color).frame(maxWidth: .infinity, alignment: .leading).lineLimit(widget ? 2 : nil)
                    .fixedSize(horizontal: false, vertical: widget)
                if let receiveDate { Text("RD " + receiveDate).font(.footnote).foregroundStyle(.secondary).fixedSize() }
            }
        }
    }
    private var receiptLabel: some View {
        Text(receipt + (applicant.isEmpty ? "" : " (" + applicant + ")"))
            .font(metrics.subtitle).foregroundStyle(.secondary).lineLimit(1)
            .minimumScaleFactor(widget ? 1 : 0.85)
    }
}
#endif
