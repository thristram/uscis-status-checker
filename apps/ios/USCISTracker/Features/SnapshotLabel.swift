import SwiftUI

struct SnapshotLabel: View {
    let snapshot: String
    var cloudSyncedAt: Date? = nil
    var cloudError: String? = nil
    var origin: BulletinOrigin? = nil
    @State private var info = false
    var body: some View {
        Button { info = true } label: {
            HStack(spacing: 4) {
                Image(systemName: cloudError != nil ? "icloud.slash" : "checkmark.icloud")
                Text("\(uiString(origin?.title ?? "Network data")) · \(uiString(cloudError == nil ? "Checked" : "Saved network copy"))")
                Spacer(); Image(systemName: "info.circle")
            }.font(.footnote).foregroundStyle(.secondary).padding(.vertical, 5)
        }.buttonStyle(.plain).sheet(isPresented: $info) {
            NavigationStack {
                Form {
                    Section("Data source") {
                        if let origin { Link(origin.title, destination: origin.url) }
                        Text("The app uses network data only. It contains no bundled bulletin or sample case data.")
                        if let cloudSyncedAt { LabeledContent("Last successful check", value: CaseDateDisplay.text(cloudSyncedAt)) }
                        Text("Visa Bulletin and History share this same dataset. GitHub is used if R2 is unavailable; Refresh Dates checks the official bulletin website on demand.").font(.subheadline).foregroundStyle(.secondary)
                    }
                    if let cloudError { Section("Refresh failed") { Text(uiString(cloudError)); Text("Showing the last successfully downloaded data.") } }
                    Section { Link("View official bulletin", destination: URL(string: "https://travel.state.gov/content/travel/en/legal/visa-law0/visa-bulletin.html")!); Text("Missing USCIS filing-chart rules remain unconfirmed.").font(.subheadline).foregroundStyle(.secondary) }
                }.navigationTitle("Bulletin source").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { info = false } } }
            }.presentationDetents([.medium, .large])
        }
    }
}

struct BulletinEmptyState: View {
    let store: AppStore
    var body: some View {
        VStack(spacing: 14) {
            if store.bulletinRefreshing { ProgressView("Loading live bulletin…") }
            else {
                ContentUnavailableView("No bulletin data", systemImage: "network.slash", description: Text("Connect to the internet and try again. No sample data is included."))
                if let error = store.bulletinError { Text(uiString(error)).font(.subheadline).foregroundStyle(.secondary) }
                Button("Try again") { Task { await store.refreshBulletin(force: true) } }.buttonStyle(.borderedProminent)
            }
        }.frame(maxWidth: .infinity, minHeight: 280)
    }
}
