import SwiftUI

struct CasesView: View {
    let store: AppStore
    let browse: () -> Void
    let openCase: (String) -> Void
    @AppStorage("hideReceipt") private var hide = false
    @AppStorage("caseSort") private var sort = CaseSort.receiptNewest.rawValue
    var body: some View {
            let records = CaseOrdering.sorted(store.visibleCases, by: CaseSort(rawValue: sort) ?? .receiptNewest)
            ScrollView {
                if store.accounts.isEmpty {
                    VStack(spacing: 16) {
                        Spacer(minLength: 30)
                        Image(systemName: "tray.fill").font(.system(size: 45)).foregroundStyle(.blue).padding(22).background(.blue.opacity(0.10), in: RoundedRectangle(cornerRadius: 26))
                        Text("Your cases, together").font(.title2.bold())
                        Text("Connect your USCIS account to see your applications and every update.").font(TableType.subtitle).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        Button("Sign in to USCIS") { store.beginSignIn() }.buttonStyle(.borderedProminent).controlSize(.large)
                        Label("Sign in on the official USCIS website", systemImage: "lock.fill").font(TableType.date).foregroundStyle(.secondary)
                        Spacer(minLength: 35)
                        Text("No account needed for visa dates").font(TableType.subtitle).foregroundStyle(.secondary)
                        Button("Browse the visa bulletin", action: browse).font(TableType.subtitle)
                    }.padding(22).frame(minHeight: 500)
                } else {
                    LazyVStack(spacing: 16) {
                        if store.visibleCases.isEmpty { ContentUnavailableView("No synced cases", systemImage: "tray", description: Text("Choose an account in Settings or reconnect to USCIS.")) }
                        ForEach(records) { record in
                            let insight = CasePresentation(record: record)
                            Button { openCase(record.id) } label: {
                                NativeCaseStatusCard(record: record, insight: insight, hide: hide) { EmptyView() }
                                    .contextMenu { Button("Copy full receipt number", systemImage: "doc.on.doc") { UIPasteboard.general.string = record.receipt } }
                            }.buttonStyle(.plain)
                        }
                        if let latest = store.visibleCases.map(\.fetchedAt).max() {
                            Text("\(uiString("Synced")) \(CaseDateDisplay.clock(latest)) · \(uiString("Pull down to refresh"))").font(TableType.date).foregroundStyle(.secondary).padding(.vertical, 5)
                        }
                    }.padding(.horizontal, TrackerStyle.pageInset).padding(.top, 12).padding(.bottom, 24)
                }
            }.refreshable { await store.refresh() }
            .onChange(of: sort) { store.publishWidgetSnapshot() }
            .toolbar { ToolbarItem(placement: .topBarLeading) {
                Menu {
                    ForEach(CaseSortField.allCases, id: \.rawValue) { field in
                        let selected = CaseSort(rawValue: sort) ?? .receiptNewest
                        Button { sort = selected.selecting(field).rawValue } label: {
                            if selected.field == field { Label(uiString(field.title), systemImage: selected.descending ? "arrow.down" : "arrow.up") }
                            else { Text(uiString(field.title)) }
                        }
                    }
                }
                label: { Image(systemName: "arrow.up.arrow.down").frame(width: 24, height: 24) }
                    .buttonStyle(.glass).buttonBorderShape(.circle).accessibilityLabel("Sort Cases")
            } }
    }
}
func receipt(_ value: String, _ hide: Bool) -> String { hide ? String(value.prefix(5)) + "••••" + String(value.suffix(4)) : value }
