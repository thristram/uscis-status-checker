import SwiftUI

struct CaseDetail: View {
    let record: CaseRecord
    let hide: Bool
    let store: AppStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("caseTimeZone") private var timeZone = "local"
    @State private var copied = false
    @State private var copyReset: Task<Void, Never>?
    @State private var raw = false
    @State private var source = false
    @State private var statusExpanded = false
    private var pinned: Bool { store.cases.first { $0.id == record.id }?.isPinned == true }
    private let insight: CasePresentation
    init(record: CaseRecord, hide: Bool, store: AppStore) {
        self.record = record; self.hide = hide; self.store = store
        insight = CasePresentation(record: record)
    }
    var body: some View {
            let timeline = insight.timeline
            let flags = insight.flags
            let notices = insight.notices
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    combinedStatus
                    Text("Timeline").font(.title3.bold())
                    TrackerCard(verticalInset: 0) {
                        if timeline.isEmpty { Text("No events provided").font(TableType.content).foregroundStyle(.secondary).padding(.vertical, 14) }
                        else {
                            VStack(spacing: 0) {
                                ForEach(Array(timeline.enumerated()), id: \.element.id) { index, event in
                                    CaseTimelineRow(entry: event, zone: timeZone, isLast: index == timeline.count - 1, isFirst: index == 0)
                                }
                            }
                        }
                    }
                    sectionTitle("Application information")
                    TrackerCard(verticalInset: 0) {
                        VStack(spacing: 0) {
                            infoRow("Receipt number") { ReceiptText(value: record.receipt, hide: hide) }
                            infoRow("Form type") { Badge(text: record.form) }
                            infoRow("Form name") { value(data("formName")) }
                            infoRow("Applicant") { value(record.applicant) }
                            infoRow("Filed") { value(CaseDateDisplay.value(insight.filing.1, zone: "UTC", time: false)) }
                            infoRow("Last updated") { value(CaseDateDisplay.value(insight.updated.1, zone: timeZone)) }
                            infoRow("Filing channel") { value(data("elisChannelType")) }
                            infoRow("App synced", divider: false) { value(CaseDateDisplay.text(record.fetchedAt, zone: timeZone)) }
                        }
                    }
                    sectionTitle("Jurisdiction")
                    TrackerCard(verticalInset: 0) {
                        VStack(spacing: 0) {
                            infoRow("Office Code") { value(record.officialStatus?.jurisdiction ?? "") }
                            infoRow("Office", divider: record.officialStatus != nil) { value(record.officialStatus?.jurisdictionDescription ?? "") }
                            if let status = record.officialStatus { infoRow("Last Checked", divider: false) { value(CaseDateDisplay.text(status.fetchedAt, zone: timeZone)) } }
                        }
                    }
                    sectionTitle("Case flags & status")
                    TrackerCard(verticalInset: 0) {
                        VStack(spacing: 0) {
                            ForEach(Array(flags.enumerated()), id: \.element.id) { index, flag in
                                infoRow(LocalizedStringKey(flag.title), divider: index != flags.count - 1) { Badge(text: flag.text, color: flag.tone.color) }
                            }
                        }
                    }
                    sectionTitle("Notices")
                    TrackerCard(verticalInset: 0) {
                        if notices.isEmpty { Text("No notice records provided. Check the official portal for documents.").font(TableType.content).foregroundStyle(.secondary).padding(.vertical, 14) }
                        else {
                            VStack(spacing: 0) {
                                ForEach(Array(notices.enumerated()), id: \.offset) { index, notice in
                                    VStack(alignment: .leading, spacing: 12) {
                                        HStack(alignment: .top, spacing: 10) {
                                            Image(systemName: "envelope.fill").font(.title3).foregroundStyle(.blue).frame(width: 44, height: 44).background(.blue.opacity(0.13), in: RoundedRectangle(cornerRadius: 11))
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(notice["actionType"].text.isEmpty ? uiString("Notice record") : notice["actionType"].text).font(TableType.title)
                                                if !notice["generationDate"].text.isEmpty { Text(CaseDateDisplay.value(notice["generationDate"].text, time: false)).font(TableType.date).foregroundStyle(.secondary) }
                                            }.frame(maxWidth: .infinity, alignment: .leading)
                                        }
                                        if !notice["appointmentDateTime"].text.isEmpty || !notice["letterId"].text.isEmpty {
                                            Divider()
                                            VStack(alignment: .leading, spacing: 8) {
                                                if !notice["appointmentDateTime"].text.isEmpty { Text(uiString("Appointment") + ": " + CaseDateDisplay.value(notice["appointmentDateTime"].text)).font(TableType.date) }
                                                if !notice["letterId"].text.isEmpty { Text(uiString("Letter ID") + ": " + notice["letterId"].text).font(.footnote.monospaced()) }
                                            }.foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                                        }
                                    }.padding(.vertical, 12)
                                    if index != notices.count - 1 { Divider() }
                                }
                            }
                        }
                    }
                    recordSection("Evidence requests", records: record.data["evidenceRequests"].items)
                    recordSection("Documents", records: record.data["documents"].items)
                    HStack(spacing: 10) {
                        Button("View JSON") { raw = true }.buttonStyle(JSONActionStyle()).frame(maxWidth: .infinity)
                        ShareLink("Export JSON", item: jsonText(record.payload)).buttonStyle(JSONActionStyle()).frame(maxWidth: .infinity)
                    }
                    Button { source = true } label: { Label("Event interpretation", systemImage: "info.circle").font(TableType.date).frame(maxWidth: .infinity) }.padding(.vertical, 5)
                }.padding(.horizontal, TrackerStyle.pageInset).padding(.top, 12).padding(.bottom, 24)
            }
        .background(TrackerStyle.canvas)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .background(NativeBackStyle(titleInset: 24).frame(width: 0, height: 0))
        .toolbar { ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button(uiString(pinned ? "Unpin case" : "Pin case"), systemImage: pinned ? "pin.slash" : "pin") { store.togglePin(record.id) }
                    Button("Copy full receipt number", systemImage: "doc.on.doc") { copyReceipt() }
                    Button("View JSON", systemImage: "curlybraces") { raw = true }
                    Button("Event interpretation", systemImage: "info.circle") { source = true }
                    ShareLink("Export JSON", item: jsonText(record.payload))
                } label: { Image(systemName: "ellipsis").font(.system(size: 17, weight: .medium)).frame(width: 24, height: 24) }
                    .buttonStyle(.glass).buttonBorderShape(.circle).accessibilityLabel("Case options")
        } }

        .sheet(isPresented: $raw) { NavigationStack { ScrollView { Text(jsonText(record.payload)).font(.subheadline.monospaced()).textSelection(.enabled).padding() }.navigationTitle("Original record").navigationBarTitleDisplayMode(.inline).toolbar { Button("Done") { raw = false } } } }
        .sheet(isPresented: $source) { interpretationSheet }
        .overlay(alignment: .bottom) {
            if copied { Text("Copied").font(TableType.date).padding(12).background(.regularMaterial, in: Capsule()).padding(.bottom, 20).accessibilityAddTraits(.updatesFrequently) }
        }
        .onDisappear { copyReset?.cancel() }
    }
    private var combinedStatus: some View {
        NativeCaseStatusCard(record: record, insight: insight, hide: hide, hasFooter: true, onCopyReceipt: { copyReceipt() }) {
            Button { withAnimation(.easeInOut(duration: 0.2)) { statusExpanded.toggle() } } label: {
                HStack(spacing: 12) {
                    Text("Case Status").font(TableType.title)
                    Spacer()
                    Image(systemName: statusExpanded ? "chevron.down" : "chevron.right").font(TableType.tag).foregroundStyle(.secondary)
                }.foregroundStyle(.primary).frame(minHeight: 44).contentShape(Rectangle())
            }.buttonStyle(.plain).padding(.bottom, statusExpanded ? 0 : 12).accessibilityValue(statusExpanded ? "Expanded" : "Collapsed")
            if statusExpanded {
                if let description = insight.officialDescription, !description.isEmpty {
                    Text(description).font(TableType.content).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
                }
                if !insight.summary.isEmpty { statusSection("Explanation", text: uiString(insight.summary)) }
            }
        }.contextMenu { Button("Copy full receipt number", systemImage: "doc.on.doc") { copyReceipt() } }
    }
    private func copyReceipt() {
        UIPasteboard.general.string = record.receipt
        copied = true; copyReset?.cancel()
        copyReset = Task { @MainActor in
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            copied = false
        }
    }
    private func statusSection(_ title: LocalizedStringKey, text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) { Text(title).font(TableType.title); Text(text).font(TableType.content).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
    }
    private var interpretationSheet: some View {
        NavigationStack {
            Form {
                Section("Status source") {
                    Text(insight.officialHeadline == nil ? "The headline and stage are interpreted from USCIS event codes using the open-source tracker dictionary. Confirm the current decision on your USCIS portal." : "The headline was captured from the official portal. Event descriptions and phases use the tracker dictionary.")
                    Text("Stages organize recorded activity; they are not a completion percentage or approval prediction. Missing flags stay unknown. Silent updates do not establish officer review.").font(TableType.content).foregroundStyle(.secondary)
                    Link("USCIS tracker source", destination: URL(string: "https://github.com/uscis-tracker/uscis-tracker.github.io")!)
                }
                Section("License") { Text(USCISCodebook.license).font(TableType.content).textSelection(.enabled) }
            }.navigationTitle("Event interpretation").navigationBarTitleDisplayMode(.inline).toolbar { Button("Done") { source = false } }
        }
    }
    private func data(_ key: String) -> String { record.data[key].text }
    private func sectionTitle(_ title: LocalizedStringKey) -> some View { Text(title).font(.title3.bold()).padding(.top, 2) }
    private func value(_ text: String) -> some View { Text(text.isEmpty ? uiString("Not provided") : text).font(TableType.content).foregroundStyle(.secondary).multilineTextAlignment(.trailing).textSelection(.enabled) }
    private func infoRow<Content: View>(_ title: LocalizedStringKey, divider: Bool = true, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 20))) { Text(title).font(TableType.label).frame(maxWidth: .infinity, alignment: .leading); content().lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.85).layoutPriority(1).frame(maxWidth: .infinity, alignment: .trailing) }.frame(minHeight: 26).padding(.vertical, 14)
            if divider { Divider() }
        }
    }
    @ViewBuilder private func recordSection(_ title: LocalizedStringKey, records: [JSONValue]) -> some View {
        if !records.isEmpty {
            sectionTitle(title)
            TrackerCard(verticalInset: 0) { VStack(spacing: 0) { ForEach(Array(records.enumerated()), id: \.offset) { index, value in
                DisclosureGroup("\(uiString("Record")) \(index + 1)") { Text(jsonText(value)).font(.footnote.monospaced()).textSelection(.enabled) }.font(TableType.content).padding(.vertical, 14)
                if index != records.count - 1 { Divider() }
            } } }
        }
    }
}
struct CaseTimelineRow: View {
    let entry: CaseTimelineEntry
    let zone: String
    let isLast: Bool
    var isFirst = false
    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                Circle().stroke(.blue, lineWidth: 1.5)
                    .overlay(Circle().fill(.blue).frame(width: 3, height: 3))
                    .background(Circle().fill(TrackerStyle.card))
                    .frame(width: 9, height: 9).frame(width: 10).padding(.top, 7)
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 12) {
                        Text(headingTitle(entry.meaning.title)).font(TableType.title).foregroundStyle(.primary).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                        EventChip(text: entry.kind == .recordUpdate ? "Updated" : entry.kind == .observedSilentUpdate ? "Silent Update" : entry.code, color: entry.kind == .event ? .orange : entry.tone.color, code: true).fixedSize(horizontal: true, vertical: false)
                    }
                    HStack(alignment: .center, spacing: 12) {
                        EventChip(text: entry.categoryLabel, color: entry.tone.color)
                        Spacer(minLength: 0)
                        Text(CaseDateDisplay.compactEvent(entry.timestamp, zone: entry.kind == .submission || entry.timestamp.count == 10 ? "UTC" : zone, time: entry.kind != .submission)).font(TableType.date).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
                    }
                    Text(uiString(entry.meaning.detail)).font(TableType.content).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }.fixedSize(horizontal: false, vertical: true).padding(.vertical, 16)
            if !isLast { Divider().padding(.leading, 22) }
        }.background {
            GeometryReader { geometry in
                Path { path in
                    path.move(to: CGPoint(x: 5, y: isFirst ? 27.5 : 0))
                    path.addLine(to: CGPoint(x: 5, y: isLast ? 27.5 : geometry.size.height))
                }.stroke(Color.secondary.opacity(0.25), lineWidth: 1)
            }
        }
    }
}

func jsonText(_ value: JSONValue) -> String { let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]; return (try? e.encode(value)).flatMap { String(data: $0, encoding: .utf8) } ?? "null" }
