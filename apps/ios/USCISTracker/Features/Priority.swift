import SwiftUI

struct PriorityView: View {
    let store: AppStore
    var onHistory: () -> Void = {}
    @Environment(\.colorScheme) private var appearance
    @AppStorage("category") private var category = "EB3"
    @AppStorage("country") private var country = "CN"
    @AppStorage("pd") private var pd = ""
    var kind: String { category.hasPrefix("F") ? "family" : "employment" }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if CalendarDate.parse(pd) == nil { setup }
                else {
                    profileCard
                    if let bulletin = store.bulletin {
                        statusCard(bulletin)
                        bulletinCard(bulletin, month: bulletin.latest, latest: true)
                        if bulletin.currentMonth() != bulletin.latest { bulletinCard(bulletin, month: bulletin.currentMonth(), latest: false) }
                    } else { BulletinEmptyState(store: store) }
                    Button { Task { await store.refreshOfficialBulletin() } } label: {
                        HStack { if store.officialRefreshing { ProgressView().controlSize(.small) }; Text("Refresh Dates") }.frame(maxWidth: .infinity)
                    }.buttonStyle(JSONActionStyle()).disabled(store.officialRefreshing)
                    Button(action: onHistory) { Text("View History").frame(maxWidth: .infinity) }.buttonStyle(JSONActionStyle())
                    if let message = store.officialRefreshError { Text(uiString(message)).font(.footnote).foregroundStyle(.secondary) }
                }
            }.padding(.horizontal, TrackerStyle.pageInset).padding(.top, 12).padding(.bottom, 24)
        }.refreshable { await store.refreshOfficialBulletin() }
    }
    private var setup: some View {
        VStack(spacing: 18) {
            Image(systemName: "calendar.badge.clock").font(.system(size: 46)).foregroundStyle(.blue).padding(24).background(.blue.opacity(0.10), in: RoundedRectangle(cornerRadius: 24))
            Text("Your Dates, at a Glance").font(.title2.bold())
            Text("Set your visa category, country of birth and priority date to see where you stand.").font(TableType.content).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Set Up Priority Profile") { store.showPrioritySettings() }.buttonStyle(.borderedProminent).controlSize(.large)
        }.frame(maxWidth: .infinity, minHeight: 380).padding(.horizontal, 16)
    }
    private func statusCard(_ bulletin: BulletinSnapshot) -> some View {
        let month = bulletin.currentMonth()
        let assessment = PriorityAssessment(pd: pd, a: bulletin.cutoff(month, kind: kind, chart: "a", category: category, country: country), b: bulletin.cutoff(month, kind: kind, chart: "b", category: category, country: country), filingChart: bulletin.filingChart(month, kind: kind, category: category, country: country))
        let waiting: Color = appearance == .dark ? .yellow : Color(red: 0.58, green: 0.42, blue: 0.03)
        let color: Color = assessment.state == .ready ? .green : assessment.state == .waiting || assessment.state == .unavailable ? waiting : .blue
        return VStack(alignment: .leading, spacing: 8) {
            Label(uiString(assessment.title), systemImage: assessment.state == .ready ? "checkmark.circle.fill" : assessment.state == .waiting ? "clock.fill" : "info.circle.fill").font(TableType.title).foregroundStyle(color)
            Text(uiString(assessment.explanation)).font(TableType.content).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 20))
    }
    private var classification: String {
        let name = category == "EB3" ? uiString("EB-3 Skilled") : categoryName(category)
        let place = country == "CN" ? uiString("Mainland China") : countryName(country)
        return name + " (" + place + ")"
    }
    private var profileCard: some View {
        TrackerCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("My Priority Date Classification", systemImage: "person").font(TableType.subtitle).foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    Button { store.showPrioritySettings() } label: { Image(systemName: "ellipsis").frame(width: 24, height: 24) }.accessibilityLabel("Edit Priority Profile")
                }
                Text(classification).font(TableType.title).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 0) { Text(uiString("Priority Date") + ": ").foregroundStyle(.secondary); Text(cutoffLabel(pd)).bold() }.font(TableType.subtitle)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    private func bulletinCard(_ bulletin: BulletinSnapshot, month: String, latest: Bool) -> some View {
        let rule = bulletin.filingChart(month, kind: kind, category: category, country: country)
        return TrackerCard(verticalInset: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 8) {
                    Label(latest ? "Latest Bulletin" : "Current Bulletin", systemImage: latest ? "calendar" : "clock")
                        .font(TableType.subtitle).foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    Badge(text: rule == "dates_for_filing" ? "Table B Open" : rule == "final_action" ? "Table B Closed" : "Filing Rule Unconfirmed", color: rule == "dates_for_filing" ? .green : .gray)
                }.padding(.top, 14).padding(.bottom, 10)
                Text((CalendarDate.parse(month + "-01").map { $0.formatted(utcFormat(.dateTime.month(.wide).year())) } ?? month) + " " + uiString("Bulletin"))
                    .font(TableType.title).fixedSize(horizontal: false, vertical: true).padding(.bottom, 10)
                if let raw = bulletin.uscisPublishedOn(month), let date = CalendarDate.parse(raw) {
                    Text(publicationDescription(date, raw: raw, elapsed: latest)).font(TableType.date).foregroundStyle(.secondary).padding(.bottom, 14)
                } else { Text("USCIS Publication Date Unavailable").font(TableType.date).foregroundStyle(.secondary).padding(.bottom, 14) }
                Divider()
                cutoffRow(bulletin, month: month, chart: "a", title: "Final Action Date (Table A)", compact: latest)
                Divider()
                cutoffRow(bulletin, month: month, chart: "b", title: "Filing Date (Table B)", compact: latest)
            }
        }
    }
    private func publicationDescription(_ date: Date, raw: String, elapsed: Bool) -> AttributedString {
        var text = AttributedString(uiString("USCIS Published") + ": ")
        var value = AttributedString(date.formatted(utcFormat(.dateTime.month(.wide).day().year())))
        value.font = .footnote.bold(); value.foregroundColor = .primary; text += value
        if elapsed, let days = CalendarDate.days(from: raw, to: CalendarDate.today(in: CaseDateDisplay.zone(CaseDateDisplay.preference))), days >= 0 {
            text += AttributedString(" · ")
            var count = AttributedString(String(days)); count.font = .footnote.bold(); count.foregroundColor = .primary; text += count
            text += AttributedString(" " + uiString("days ago"))
        }
        return text
    }
    private func cutoffRow(_ bulletin: BulletinSnapshot, month: String, chart: String, title: String, compact: Bool) -> some View {
        let value = bulletin.cutoff(month, kind: kind, chart: chart, category: category, country: country)
        let previous = bulletin.cutoff(CalendarDate.previousMonth(month), kind: kind, chart: chart, category: category, country: country)
        return HStack(alignment: .center, spacing: 12) {
            Text(uiString(title)).font(TableType.label).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 6) {
                Text(cutoffLabel(value)).font(compact ? TableType.label : TableType.title).lineLimit(2)
                MovementView(current: value, previous: previous, stable: true, font: compact ? .caption : .footnote)
            }
        }.padding(.vertical, 14)
    }
}
