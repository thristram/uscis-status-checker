import SwiftUI

// Shared tokens match the approved compact mock in both light and dark appearances.
enum TrackerStyle {
    static var canvas: Color { Color(uiColor: .systemGroupedBackground) }
    static var card: Color { Color(uiColor: .secondarySystemGroupedBackground) }
    static let radius: CGFloat = 20
    static let pageInset: CGFloat = 20
    static let cardInset: CGFloat = 18
}
// Shared row hierarchy: titles 17, secondary/body 15, tags/dates 13 at default size.
// Semantic fonts retain Dynamic Type scaling and system appearance colors.
enum TableType {
    static let title: Font = .headline.weight(.semibold)
    static let label: Font = .subheadline.weight(.semibold)
    static let subtitle: Font = .subheadline
    static let content: Font = .subheadline
    static let tag: Font = .footnote.weight(.medium)
    static let date: Font = .footnote
}
struct TrackerCard<Content: View>: View {
    let content: Content
    let verticalInset: CGFloat
    init(verticalInset: CGFloat = TrackerStyle.cardInset, @ViewBuilder content: () -> Content) { self.verticalInset = verticalInset; self.content = content() }
    var body: some View { content.padding(.horizontal, TrackerStyle.cardInset).padding(.vertical, verticalInset).frame(maxWidth: .infinity, alignment: .leading).background(TrackerStyle.card, in: RoundedRectangle(cornerRadius: TrackerStyle.radius)) }
}
struct Badge: View {
    var text: String
    var color: Color = .blue
    @Environment(\.locale) private var locale
    var body: some View {
        Text(LocalizedStringKey(text)).environment(\.locale, locale).font(TableType.tag).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 9).padding(.vertical, 5)
            .foregroundStyle(color).background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 6))
    }
}
struct GlassAction: View {
    let title: LocalizedStringKey
    let symbol: String
    let action: () -> Void
    var body: some View {
        Button(action: action) { Image(systemName: symbol).font(.system(size: 17, weight: .medium)).frame(width: 28, height: 28) }
            .buttonStyle(.glass).buttonBorderShape(.circle).controlSize(.regular).frame(minWidth: 44, minHeight: 44).accessibilityLabel(title)
    }
}
struct FilterMenuLabel: View {
    let text: String
    var body: some View {
        HStack(spacing: 4) {
            Text(uiString(text)).font(.subheadline.weight(.medium)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 1)
            Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
        }.foregroundStyle(.primary).padding(.horizontal, 12).padding(.vertical, 10).frame(maxWidth: .infinity, minHeight: 44)
            .background(TrackerStyle.card, in: RoundedRectangle(cornerRadius: 10)).contentShape(Rectangle())
    }
}
func categoryName(_ raw: String, compact: Bool = false) -> String {
    let names = ["EB1":"EB-1", "EB2":"EB-2", "EB3":compact ? "EB-3" : "EB-3 Skilled", "EW":"Other workers", "EB4":"EB-4", "EB4_RW":"Religious workers", "EB5_UNRESERVED":"EB-5 Unreserved", "EB5_UNRESERVED_I5_R5":"EB-5 Unreserved", "EB5_RURAL":"EB-5 Rural", "EB5_HIGH_UNEMPLOYMENT":"EB-5 High unemployment", "EB5_INFRASTRUCTURE":"EB-5 Infrastructure"]
    return uiString(names[raw] ?? raw.replacingOccurrences(of: "_", with: " "))
}
func cutoffLabel(_ value: String?) -> String {
    guard let value else { return uiString("Not listed") }
    if value == "C" { return uiString("Current") }; if value == "U" { return uiString("Unavailable") }
    guard let date = CalendarDate.parse(value) else { return value }
    return date.formatted(utcFormat(.dateTime.year().month(.abbreviated).day()))
}
func monthLabel(_ value: String) -> String {
    guard let date = CalendarDate.parse(value + "-01") else { return value }
    return date.formatted(utcFormat(.dateTime.month(.abbreviated).year()))
}
struct MovementView: View {
    let current: String?
    let previous: String?
    var stable = false
    var font: Font = .footnote
    var body: some View {
        if stable {
            Text(uiString(stableText)).font(font.weight(.medium)).lineLimit(1).monospacedDigit()
                .foregroundStyle(stableColor).padding(.horizontal, 9).padding(.vertical, 5).frame(minHeight: 28)
                .background(stableColor.opacity(0.13), in: Capsule())
        } else if let current, let previous {
            if current == previous { Text("Unchanged").font(font).foregroundStyle(.secondary) }
            else if let n = CalendarDate.days(from: previous, to: current) {
                HStack(spacing: 3) { Image(systemName: n > 0 ? "arrow.up" : "arrow.down"); Text("\(n > 0 ? "+" : "")\(n) \(uiString("days"))") }.font(font.weight(.medium)).foregroundStyle(n > 0 ? Color.blue : Color.red).padding(.horizontal, 9).padding(.vertical, 5).background((n > 0 ? Color.blue : Color.red).opacity(0.13), in: Capsule())
            }
            else { Badge(text: current == "C" ? "Now current" : current == "U" ? "Unavailable" : "From \(previous)", color: current == "U" ? .orange : .blue) }
        } else { Text("No comparison").font(font).foregroundStyle(.secondary) }
    }
    private var stableText: String {
        guard let current, let previous else { return "No comparison" }
        if current == previous { return "Unchanged" }
        if let days = CalendarDate.days(from: previous, to: current) { return "\(days > 0 ? "+" : "")\(days) \(uiString("days"))" }
        return current == "C" ? "Now current" : current == "U" ? "Unavailable" : "From \(previous)"
    }
    private var stableColor: Color {
        guard let current, let previous, current != previous else { return .secondary }
        if let days = CalendarDate.days(from: previous, to: current) { return days > 0 ? .blue : .red }
        return current == "U" ? .orange : .blue
    }
}

func uiString(_ key: String) -> String {
    let preference = UserDefaults.standard.string(forKey: "language") ?? "system"
    let language = preference == "system" ? Locale.preferredLanguages.first ?? "en" : preference
    let resource = language.hasPrefix("zh") ? "zh-Hans" : "en"
    guard let path = Bundle.main.path(forResource: resource, ofType: "lproj"), let bundle = Bundle(path: path) else { return key }
    return bundle.localizedString(forKey: key, value: key, table: nil)
}
func utcFormat(_ input: Date.FormatStyle) -> Date.FormatStyle {
    var format = input; format.timeZone = TimeZone(secondsFromGMT: 0)!
    let preference = UserDefaults.standard.string(forKey: "language") ?? "system"
    if preference != "system" { format.locale = Locale(identifier: preference) }
    return format
}

// Keep the system back indicator, accessibility label, menu and interactive pop.
// Only its visible text is suppressed; never replace it with a custom button.
struct NativeBackStyle: UIViewControllerRepresentable {
    var titleInset: CGFloat? = nil
    func makeUIViewController(context: Context) -> BackStyleController { let controller = BackStyleController(); controller.titleInset = titleInset; return controller }
    func updateUIViewController(_ controller: BackStyleController, context: Context) { controller.titleInset = titleInset; controller.apply() }
    final class BackStyleController: UIViewController {
        var titleInset: CGFloat?
        private weak var styledBar: UINavigationBar?
        private var previousMargins: NSDirectionalEdgeInsets?
        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            if let previousMargins { styledBar?.directionalLayoutMargins = previousMargins }
            styledBar = nil; previousMargins = nil
        }
        override func viewWillAppear(_ animated: Bool) { super.viewWillAppear(animated); apply() }
        override func didMove(toParent parent: UIViewController?) { super.didMove(toParent: parent); apply() }
        func apply() {
            var ancestor: UIViewController? = parent
            var visited: Set<ObjectIdentifier> = []
            func minimize(_ controller: UIViewController) {
                if controller.navigationItem.backButtonDisplayMode != .minimal {
                    controller.navigationItem.backButtonDisplayMode = .minimal
                }
            }
            while let controller = ancestor {
                minimize(controller)
                if let navigation = controller.navigationController, visited.insert(ObjectIdentifier(navigation)).inserted {
                    navigation.viewControllers.forEach(minimize)
                    if let titleInset {
                        let bar = navigation.navigationBar
                        if styledBar !== bar { previousMargins = bar.directionalLayoutMargins; styledBar = bar }
                        if bar.directionalLayoutMargins.leading != titleInset { var margins = bar.directionalLayoutMargins; margins.leading = titleInset; bar.directionalLayoutMargins = margins }
                    }
                }
                ancestor = controller.parent
            }
        }
    }
}

// Horizontal chart inspection is reserved for Charts; page swipes start elsewhere.
struct PagingExclusionKey: PreferenceKey {
    static var defaultValue: [CGRect] { [] }
    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) { value += nextValue() }
}
extension View {
    func reservesHorizontalInteraction() -> some View {
        background(GeometryReader { proxy in Color.clear.preference(key: PagingExclusionKey.self, value: [proxy.frame(in: .global)]) })
    }
}

// Geometry updates belong to the gesture adapter, not the root that owns every
// navigation stack. Chart scrolling must not invalidate all four feature trees.
struct HorizontalPageSwipe: ViewModifier {
    let enabled: Bool
    let reservesChart: Bool
    let onSwipe: (_ forward: Bool, _ trailingEdge: Bool) -> Void
    @State private var geometry = PageSwipeGeometry()
    func body(content: Content) -> some View {
        content
            .background(GeometryReader { proxy in
                Color.clear.onAppear { geometry.update(bounds: proxy.frame(in: .global)) }
                    .onChange(of: proxy.size) { geometry.update(bounds: proxy.frame(in: .global)) }
            })
            .onPreferenceChange(PagingExclusionKey.self) { geometry.update(exclusions: $0) }
            .simultaneousGesture(DragGesture(minimumDistance: 45, coordinateSpace: .global).onEnded { value in
                let (bounds, exclusions) = geometry.snapshot()
                guard enabled, abs(value.translation.width) > 85,
                      abs(value.translation.width) > abs(value.translation.height) * 2,
                      !(reservesChart && exclusions.contains(where: { $0.contains(value.startLocation) })) else { return }
                onSwipe(value.translation.width < 0, value.startLocation.x > bounds.maxX - 32)
            }, including: enabled ? .all : .none)
    }
}

// Reserve each menu's natural text width before distributing spare space.
// At large text sizes, stack the same menus instead of splitting words.
struct FilterRowLayout: Layout {
    var spacing: CGFloat = 6
    private func plan(width: CGFloat?, subviews: Subviews) -> (widths: [CGFloat], vertical: Bool) {
        let natural = subviews.map { $0.sizeThatFits(.unspecified).width }
        let total = natural.reduce(0, +) + spacing * CGFloat(max(0, natural.count - 1))
        let available = width ?? total
        if total > available { return (Array(repeating: available, count: natural.count), true) }
        let extra = (available - total) / CGFloat(max(1, natural.count))
        return (natural.map { $0 + extra }, false)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let arrangement = plan(width: proposal.width, subviews: subviews)
        let sizes = subviews.indices.map { subviews[$0].sizeThatFits(ProposedViewSize(width: arrangement.widths[$0], height: nil)) }
        let gap = spacing * CGFloat(max(0, sizes.count - 1))
        return CGSize(width: proposal.width ?? sizes.reduce(0) { $0 + $1.width } + gap,
                      height: arrangement.vertical ? sizes.reduce(0) { $0 + $1.height } + gap : sizes.map(\.height).max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let arrangement = plan(width: bounds.width, subviews: subviews)
        var origin = bounds.origin
        for index in subviews.indices {
            let proposed = ProposedViewSize(width: arrangement.widths[index], height: nil)
            subviews[index].place(at: origin, anchor: .topLeading, proposal: proposed)
            if arrangement.vertical { origin.y += subviews[index].sizeThatFits(proposed).height + spacing }
            else { origin.x += arrangement.widths[index] + spacing }
        }
    }
}

func numericDate(_ date: Date) -> String { date.formatted(utcFormat(.dateTime.month(.twoDigits).day(.twoDigits).year())) }

struct EventChip: View {
    let text: String
    var color: Color = .blue
    var code = false
    var body: some View {
        Text(uiString(text)).font(code ? .system(.footnote, design: .monospaced).weight(.medium) : TableType.tag)
            .padding(.horizontal, 8).padding(.vertical, 4).foregroundStyle(color)
            .background(color.opacity(0.09), in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(color.opacity(0.35), lineWidth: 1))
    }
}
struct JSONActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(.blue).background(.blue.opacity(configuration.isPressed ? 0.24 : 0.15), in: RoundedRectangle(cornerRadius: 14))
    }
}

func headingTitle(_ key: String) -> String {
    let value = uiString(key)
    let preference = UserDefaults.standard.string(forKey: "language") ?? "system"
    let language = preference == "system" ? Locale.preferredLanguages.first ?? "en" : preference
    guard !language.hasPrefix("zh") else { return value }
    let words = value.split(separator: " ")
    let minor: Set<String> = ["a", "an", "the", "and", "or", "but", "for", "of", "to", "at", "by", "in", "on", "with", "from"]
    return words.enumerated().map { index, word in
        if index > 0 && index < words.count - 1 && minor.contains(word.lowercased()) { return word.lowercased() }
        return word.prefix(1).uppercased() + word.dropFirst()
    }.joined(separator: " ")
}

// Stable table columns across all rows; category 24%, date columns 38% each.
struct BulletinColumns: Layout {
    var spacing: CGFloat = 8
    private func widths(_ width: CGFloat, count: Int) -> [CGFloat] {
        let usable = max(0, width - spacing * CGFloat(max(0, count - 1)))
        return count == 3 ? [usable * 0.24, usable * 0.38, usable * 0.38] : Array(repeating: usable / CGFloat(max(1, count)), count: count)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320, columns = widths(width, count: subviews.count)
        return CGSize(width: width, height: subviews.indices.map { subviews[$0].sizeThatFits(ProposedViewSize(width: columns[$0], height: nil)).height }.max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let columns = widths(bounds.width, count: subviews.count)
        var x = bounds.minX
        for i in subviews.indices { subviews[i].place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading, proposal: ProposedViewSize(width: columns[i], height: nil)); x += columns[i] + spacing }
    }
}

// Hit-test data does not drive layout. Keeping it out of observable state avoids
// preference -> State -> layout feedback during scrolling and tab transitions.
// Sendability is safe because all mutable fields are protected by the lock.
private final class PageSwipeGeometry: @unchecked Sendable {
    private let lock = NSLock()
    private var bounds: CGRect = .zero
    private var exclusions: [CGRect] = []
    func update(bounds: CGRect) { lock.lock(); defer { lock.unlock() }; self.bounds = bounds }
    func update(exclusions: [CGRect]) { lock.lock(); defer { lock.unlock() }; self.exclusions = exclusions }
    func snapshot() -> (CGRect, [CGRect]) { lock.lock(); defer { lock.unlock() }; return (bounds, exclusions) }
}
