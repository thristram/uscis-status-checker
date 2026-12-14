import SwiftUI

struct TrackerRoot: View {
    @State private var store = AppStore()
    @AppStorage("onboarded") private var onboarded = false
    @AppStorage("language") private var language = "system"
    @State private var tab = 0
    @State private var historyRequest = UUID()
    @State private var casePath: [String] = []
    @State private var forwardCase: String?
    @AppStorage("hideReceipt") private var hide = false
    @AppStorage("caseTimeZone") private var timeZone = "local"
    @Environment(\.scenePhase) private var scenePhase
    @State private var refreshOnActivation = true
#if UI_INSPECTION && targetEnvironment(simulator)
    @State private var inspectionProfile = false
#endif
    var body: some View {
        TabView(selection: $tab) {
            Tab("My cases", systemImage: "tray", value: 0) { casesShell }
            Tab("Priority date", systemImage: "calendar", value: 1) { shell("Priority date") { PriorityView(store: store, onHistory: { historyRequest = UUID(); tab = 3 }) } }
            Tab("Visa Bulletin", systemImage: "tablecells", value: 2) { shell("Visa Bulletin") { BulletinView(store: store, history: false) } }
            Tab("History", systemImage: "chart.xyaxis.line", value: 3) { shell("History") { BulletinView(store: store, history: true).id(historyRequest) } }
        }
#if UI_INSPECTION && targetEnvironment(simulator)
        .sheet(isPresented: $inspectionProfile) { NavigationStack { ProfileView { inspectionProfile = false } } }
        .task {
            let environment = ProcessInfo.processInfo.environment
            let touring = environment["UI_INSPECTION_AUTOTOUR"] == "1"
            let pages = environment["UI_INSPECTION_PAGE"].map { [$0] } ?? (touring ? ["bulletin", "profile", "cases", "detail", "priority", "history", "settings"] : [])
            // Deterministic visual review through the real feature views, without auth.
            for page in pages {
                guard !Task.isCancelled else { return }
                store.dismissSheet(); inspectionProfile = false; casePath = []
                switch page {
                case "cases": tab = 0
                case "detail": tab = 0; if let id = store.cases.first?.id { casePath = [id] }
                case "priority": tab = 1
                case "bulletin": tab = 2
                case "history": tab = 3
                case "settings": store.sheet = .settings
                default: inspectionProfile = true
                }
                print("UI inspection page: " + page)
                if !touring { return }
                do { try await Task.sleep(for: .seconds(page == "bulletin" ? 90 : 25)) } catch { return }
            }
        }
#endif
        .sheet(isPresented: Binding(get: { store.sheet != nil }, set: { if !$0 { store.dismissSheet() } })) {
            if let item = store.sheet {
                switch item { case .settings: SettingsView(store: store); case .signIn(let account): AccountSessionView(store: store, account: account) }
            }
        }
        .sheet(isPresented: Binding(get: { store.officialPages.needsVerification }, set: { if !$0 && store.officialPages.needsVerification { store.cancelOfficialRefresh() } })) { BulletinVerificationView(store: store) }
        .fullScreenCover(isPresented: Binding(get: { !onboarded }, set: { onboarded = !$0 })) { NavigationStack { ProfileView(welcome: true) { onboarded = true } } }
        .alert("Sync needs attention", isPresented: Binding(get: { store.error != nil && store.sheet == nil }, set: { if !$0 { store.error = nil } })) { Button("OK") { store.error = nil } } message: { Text(store.error ?? "") }
        .onChange(of: scenePhase) { _, phase in if phase == .background { refreshOnActivation = true } }
        .task(id: scenePhase) {
            guard scenePhase == .active, refreshOnActivation else { return }
            refreshOnActivation = false
            if !store.accounts.isEmpty { await store.refresh() }
        }
        .task { await store.refreshBulletin(); store.publishWidgetSnapshot() }
        .onChange(of: hide) { store.publishWidgetSnapshot() }
        .onChange(of: language) { store.publishWidgetSnapshot() }
        .onChange(of: timeZone) { store.publishWidgetSnapshot() }
        .onOpenURL { url in
            guard url.scheme == "uscistracker" else { return }
            if url.host == "case" { let id = String(url.path.dropFirst()); if store.cases.contains(where: { $0.id == id }) { tab = 0; casePath = [id] } else { store.error = "This case is no longer available. Sync your account or edit the widget." } }
            else if url.host == "cases" {
                tab = 0; casePath = []
                let account = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "account" })?.value.flatMap(UUID.init(uuidString:))
                store.selectedAccount = account
                if let account, !store.accounts.contains(where: { $0.id == account }) { store.error = "This account is no longer connected. Edit the widget to choose an available account." }
            }
        }
        .environment(\.locale, Locale(identifier: language == "system" ? Locale.current.identifier : language))
    }
    private var pageSwipe: HorizontalPageSwipe {
        HorizontalPageSwipe(enabled: store.sheet == nil && onboarded && (casePath.isEmpty || tab != 0), reservesChart: tab == 3) { forward, trailingEdge in
            if tab == 0, forward, trailingEdge,
               let id = forwardCase, store.cases.contains(where: { $0.id == id }) {
                casePath.append(id); forwardCase = nil
            } else {
                tab = min(3, max(0, tab + (forward ? 1 : -1)))
            }
        }
    }
    private var casesShell: some View {
        NavigationStack(path: $casePath) {
            CasesView(store: store, browse: { tab = 2 }, openCase: { id in forwardCase = nil; casePath.append(id) })
                .modifier(pageSwipe)
                .navigationTitle("My cases")
                .navigationBarTitleDisplayMode(.large)
                .background(TrackerStyle.canvas)
                .background(NativeBackStyle().frame(width: 0, height: 0))
                .toolbar { settingsAction }
                .navigationDestination(for: String.self) { id in
                    if let record = store.cases.first(where: { $0.id == id }) {
                        CaseDetail(record: record, hide: hide, store: store)
                    }
                }
        }.onChange(of: casePath) { old, new in
            if new.count < old.count { forwardCase = old.last }
        }
    }
    private var settingsAction: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button("Settings", systemImage: "gearshape") { store.sheet = .settings }
                .labelStyle(.iconOnly)
        }
    }
    func shell<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        NavigationStack {
            content()
                .modifier(pageSwipe)
                .background(TrackerStyle.canvas)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.large)
                .background(NativeBackStyle().frame(width: 0, height: 0))
                .toolbar { settingsAction }
        }
    }
}
