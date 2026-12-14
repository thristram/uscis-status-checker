import SwiftUI

struct AccountSessionView: View {
    let store: AppStore
    let account: Account
    var body: some View {
        NavigationStack {
            OfficialWebView(view: store.sessions.webView(for: account.id))
                .navigationTitle(uiString("USCIS sign-in")).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) { GlassAction(title: "Close", symbol: "xmark") { store.dismissSheet() } }.sharedBackgroundVisibility(.hidden)
                }
                .safeAreaInset(edge: .bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) { ProgressView().controlSize(.small); Text(uiString(store.loginProgress)).font(.subheadline.weight(.medium)) }
                        if let error = store.loginError {
                            Text(uiString(error)).font(.subheadline).foregroundStyle(.orange)
                            Button("Sign In Again") { store.restartLogin(account) }.font(.subheadline.weight(.semibold))
                        }
                        Text("Complete sign-in and verification here. My USCIS opens and syncs automatically.").font(.footnote).foregroundStyle(.secondary)
                    }.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(.regularMaterial)
                }
        }
    }
}
