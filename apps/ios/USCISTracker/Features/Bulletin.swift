import SwiftUI
import Charts

struct BulletinView: View {
    let store: AppStore
    let history: Bool
    @AppStorage("category") private var profileCategory = "EB3"
    @AppStorage("country") private var profileCountry = "CN"
    @AppStorage("pd") private var pd = ""
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var chart = "a"
    @State private var kind = "employment"
    @State private var month = ""
    @State private var country = "CN"
    @State private var category = "EB3"
    @State private var showPD = true
    @State private var range = 12
    @State private var selectedDate: Date?
    @State private var historyCategory: String?
    @State private var recordYear = ""
    var body: some View {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("Chart", selection: $chart) { Text("A · Final action").tag("a"); Text("B · Filing dates").tag("b") }.pickerStyle(.segmented)
                    filters
                    if let b = store.bulletin {
                        if history { historyContent(b) }
                        else { bulletinTable(b) }
                        SnapshotLabel(snapshot: b.snapshot, cloudSyncedAt: store.bulletinSyncedAt, cloudError: store.bulletinError, origin: store.bulletinOrigin)
                    } else { BulletinEmptyState(store: store) }
                }.padding(.horizontal, TrackerStyle.pageInset).padding(.top, 12).padding(.bottom, 24)
            }.refreshable { await store.refreshBulletin(force: true) }
        .task { applyProfile() }
        .onChange(of: profileCountry) { country = profileCountry }
        .onChange(of: profileCategory) { applyProfile() }
        .onChange(of: kind) { validateCategory() }
        .onChange(of: month) { validateCategory() }
        .onChange(of: store.bulletin?.latest) { old, new in if month.isEmpty || month == old { month = new ?? month }; validateCategory() }
        .onChange(of: chart) { validateCategory() }
        .sheet(item: Binding(get: { historyCategory.map { HistorySelection(id: $0) } }, set: { historyCategory = $0?.id })) { selection in
            NavigationStack { BulletinView(store: store, history: true, initialCategory: selection.id, initialMonth: month, initialCountry: country, initialChart: chart).navigationTitle("History").navigationBarTitleDisplayMode(.large).toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { historyCategory = nil } } } }
        }
    }
    var initialCategory: String? = nil
    var initialMonth: String? = nil
    var initialCountry: String? = nil
    var initialChart: String? = nil
    private func applyProfile() { if month.isEmpty { month = initialMonth ?? store.bulletin?.latest ?? ""; chart = initialChart ?? "a" }; country = initialCountry ?? profileCountry; category = initialCategory ?? profileCategory; kind = category.hasPrefix("F") ? "family" : "employment"; validateCategory() }
    private func validateCategory() { guard let b = store.bulletin else { return }; let values = available(b); if !values.contains(category) { category = values.first ?? category } }
    private var filters: some View {
        FilterRowLayout(spacing: 6) {
            Menu { Button("Employment") { kind = "employment" }; Button("Family") { kind = "family" } } label: { FilterMenuLabel(text: uiString(kind == "employment" ? "Employment" : "Family")) }
            if !history { Menu { ForEach(store.bulletin?.months.keys.sorted().reversed().map { $0 } ?? [], id: \.self) { m in Button(monthLabel(m)) { month = m } } } label: { FilterMenuLabel(text: monthLabel(month)) } }
            Menu { ForEach(countries, id: \.self) { c in Button(countryName(c)) { country = c } } } label: { FilterMenuLabel(text: countryName(country)) }
        }.buttonStyle(.plain)
    }
    private func available(_ b: BulletinSnapshot) -> [String] {
        let keys = b.months[month]?[kind + "_" + chart]?.keys.map { $0 } ?? []
        let priority = ["EB1", "EB2", "EB3", "EB4", "EW"]
        return keys.sorted { let a = priority.firstIndex(of: $0) ?? (5 + (categories.firstIndex(of: $0) ?? 99)), z = priority.firstIndex(of: $1) ?? (5 + (categories.firstIndex(of: $1) ?? 99)); return a == z ? $0 < $1 : a < z }
    }
    private func bulletinTable(_ b: BulletinSnapshot) -> some View {
        let list = available(b)
        // Readability takes priority over fitting every category on one screen.
        let rowHeight: CGFloat = typeSize.isAccessibilitySize ? 112 : 72
        return VStack(spacing: 0) {
            tableHeader
            ForEach(list, id: \.self) { c in
                Button { historyCategory = c } label: {
                    (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(BulletinColumns())) {
                        Text(categoryName(c, compact: true)).font(.footnote.weight(.semibold)).lineLimit(2).truncationMode(.tail).multilineTextAlignment(.center).frame(maxWidth: .infinity)
                        cutoffCell(b, c, country)
                        cutoffCell(b, c, country == "ROW" ? "CN" : "ROW")
                    }.frame(minHeight: rowHeight).contentShape(Rectangle())
                }.buttonStyle(.plain)
                if c != list.last { Divider() }
            }
        }.padding(.horizontal, 16).background(TrackerStyle.card, in: RoundedRectangle(cornerRadius: 24))
    }
    private var tableHeader: some View {
        BulletinColumns() { Text("Category").frame(maxWidth: .infinity); Text(countryName(country)).frame(maxWidth: .infinity); Text(country == "ROW" ? "China" : "Rest of world").frame(maxWidth: .infinity) }.font(.footnote.weight(.semibold)).lineLimit(2).truncationMode(.tail).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.vertical, 16)
    }
    private func cutoffCell(_ b: BulletinSnapshot, _ c: String, _ column: String) -> some View {
        let value = b.cutoff(month, kind: kind, chart: chart, category: c, country: column)
        let previous = b.cutoff(CalendarDate.previousMonth(month), kind: kind, chart: chart, category: c, country: column)
        return VStack(spacing: 6) {
            if value == "C" { Text("Current").font(.footnote.weight(.semibold)).lineLimit(2).foregroundStyle(.blue).padding(.horizontal, 12).padding(.vertical, 6).background(.blue.opacity(0.15), in: Capsule()) }
            else { Text(cutoffLabel(value)).font(.footnote.weight(.semibold)).lineLimit(2).truncationMode(.tail).monospacedDigit() }
            if value != "C" { MovementView(current: value, previous: previous, font: .caption) }
        }.multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.vertical, 12)
    }
    private func historyContent(_ b: BulletinSnapshot) -> some View {
        let displayedMonths = months(b)
        let inspectedMonth = selectedMonth(displayedMonths)
        let years = Array(Set(b.months.keys.map { String($0.prefix(4)) })).sorted().reversed()
        let year = recordYear.isEmpty ? String(b.latest.prefix(4)) : recordYear
        let records = b.months.keys.filter { $0.hasPrefix(year + "-") }.sorted().reversed()
        return VStack(spacing: 10) {
            Picker("Range", selection: $range) { Text("3 mo").tag(3); Text("1 yr").tag(12); Text("2 yr").tag(24); Text("5 yr").tag(60); Text("All").tag(1000) }.pickerStyle(.segmented)
            TrackerCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 5) {
                            Menu { ForEach(available(b), id: \.self) { c in Button(categoryName(c)) { category = c } } } label: { HStack(spacing: 5) { Text(categoryName(category)).font(.subheadline.weight(.semibold)); Image(systemName: "chevron.down").font(.footnote) }.foregroundStyle(.primary) }
                            Text(monthLabel(inspectedMonth)).font(.footnote).foregroundStyle(.secondary)

                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 6) {
                            Text(cutoffLabel(b.cutoff(inspectedMonth, kind: kind, chart: chart, category: category, country: country))).font(.subheadline.weight(.semibold)).foregroundStyle(.blue)
                            MovementView(current: b.cutoff(inspectedMonth, kind: kind, chart: chart, category: category, country: country), previous: b.cutoff(CalendarDate.previousMonth(inspectedMonth), kind: kind, chart: chart, category: category, country: country), stable: true)
                        }
                    }
                    chartView(b).reservesHorizontalInteraction()
                    HStack { Label("Cutoff date", systemImage: "minus").foregroundStyle(.blue); Spacer(); if showPD && CalendarDate.parse(pd) != nil { Label("My PD", systemImage: "minus").foregroundStyle(.orange) } }.font(.footnote)
                    Text("C · Current    U · Unavailable    Missing values break the line").font(.footnote).foregroundStyle(.secondary)
                }
            }
            VStack(spacing: 0) { Toggle("Show my priority date", isOn: $showPD).font(.body).disabled(CalendarDate.parse(pd) == nil).padding(18); Divider().padding(.horizontal, 18) }.background(TrackerStyle.card, in: RoundedRectangle(cornerRadius: 20))
            HStack { Text("Monthly record").font(.title3.bold()); Spacer(); Menu { ForEach(Array(years), id: \.self) { value in Button(value) { recordYear = value } } } label: { HStack { Text(year); Image(systemName: "chevron.down") }.font(.subheadline.weight(.semibold)) }.accessibilityLabel("Record Year") }.padding(.top, 12)
            LazyVStack(spacing: 0) {
                ForEach(Array(records.prefix(12)), id: \.self) { m in
                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) {
                                Text(monthLabel(m)).font(.body.weight(.medium))
                                if b.filingChart(m, kind: kind, category: category, country: country) == "dates_for_filing" {
                                    Circle().fill(.green).frame(width: 6, height: 6).accessibilityLabel("Table B Open")
                                }
                            }
                            Text(uiString("USCIS Published") + ": " + (b.uscisPublishedOn(m).flatMap { CalendarDate.parse($0) }.map(numericDate) ?? uiString("Not provided"))).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text(cutoffLabel(b.cutoff(m, kind: kind, chart: chart, category: category, country: country))).font(.subheadline.weight(.medium))
                            MovementView(current: b.cutoff(m, kind: kind, chart: chart, category: category, country: country), previous: b.cutoff(CalendarDate.previousMonth(m), kind: kind, chart: chart, category: category, country: country))
                        }
                    }.padding(.horizontal, 18).padding(.vertical, 16)
                    if m != records.last { Divider().padding(.leading, 13) }
                }
            }.background(TrackerStyle.card, in: RoundedRectangle(cornerRadius: 24))
            HStack(spacing: 6) {
                Circle().fill(.green).frame(width: 6, height: 6).accessibilityHidden(true)
                Text("Table B Open").font(.caption).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    private func months(_ b: BulletinSnapshot) -> [String] { Array(b.months.keys.sorted().filter { $0 <= month }.suffix(range)) }
    private func selectedMonth(_ values: [String]) -> String {
        guard let selectedDate else { return values.last ?? month }
        return values.compactMap { value in CalendarDate.parse(value + "-01").map { (value, abs($0.timeIntervalSince(selectedDate))) } }.min { $0.1 < $1.1 }?.0 ?? month
    }
    private func chartView(_ b: BulletinSnapshot) -> some View {
        let points = b.history(kind: kind, chart: chart, category: category, country: country, through: month, limit: range)
        let times = points.map { $0.date.timeIntervalSince1970 } + (showPD ? CalendarDate.parse(pd).map { [$0.timeIntervalSince1970] } ?? [] : [])
        let low = times.min() ?? 0, high = times.max() ?? 86400
        let padding = max(86400 * 20, (high - low) * 0.12)
        return Group {
            if points.isEmpty {
                Text("No dated cutoffs in this range. See monthly records for Current or Unavailable values.").font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 190)
            } else {
                Chart {
            ForEach(points) { point in
                if let x = CalendarDate.parse(point.month + "-01") {
                    LineMark(x: .value("Month", x), y: .value("Cutoff", point.date.timeIntervalSince1970), series: .value("Segment", point.segment)).interpolationMethod(.stepEnd).foregroundStyle(.blue)
                }
            }
            if selectedDate != nil {
                let selected = selectedMonth(months(b))
                if let x = CalendarDate.parse(selected + "-01") {
                    RuleMark(x: .value("Selected month", x)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    if let raw = b.cutoff(selected, kind: kind, chart: chart, category: category, country: country), let y = CalendarDate.parse(raw) {
                        RuleMark(y: .value("Selected cutoff", y.timeIntervalSince1970)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        PointMark(x: .value("Month", x), y: .value("Cutoff", y.timeIntervalSince1970)).foregroundStyle(.blue).symbolSize(60)
                    }
                }
            }
            if showPD, let date = CalendarDate.parse(pd) { RuleMark(y: .value("PD", date.timeIntervalSince1970)).foregroundStyle(.orange).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4])) }
        }
        .chartYScale(domain: (low - padding)...(high + padding))
        .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in AxisGridLine(); AxisValueLabel(anchor: .trailing) { if let n = value.as(Double.self) { Text(Date(timeIntervalSince1970: n).formatted(utcFormat(.dateTime.year().month(.twoDigits)))).font(.footnote) } } } }
        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 3)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.year(.twoDigits).month(.twoDigits), anchor: .top) } }
        .chartXSelection(value: $selectedDate)
        .frame(height: 240)
        .accessibilityLabel("Historical cutoff dates, increasing dates rise upward. Select a month to inspect its record.")
            }
        }
    }
}
private struct HistorySelection: Identifiable { let id: String }
