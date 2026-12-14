import SwiftUI

struct BulletinVerificationView: View {
    let store: AppStore
    var body: some View {
        NavigationStack {
            Group { if let view = store.officialPages.view { OfficialWebView(view: view) } else { ProgressView() } }
                .navigationTitle("Verify Official Website").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { GlassAction(title: "Close", symbol: "xmark") { store.cancelOfficialRefresh() } }.sharedBackgroundVisibility(.hidden) }
                .safeAreaInset(edge: .bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(uiString(store.officialPages.status)).font(.subheadline.weight(.semibold))
                        Text("Complete the website verification. The latest bulletin will open, update your dates and close automatically.").font(.footnote).foregroundStyle(.secondary)
                    }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(.regularMaterial)
                }
                .interactiveDismissDisabled()
        }
    }
}
