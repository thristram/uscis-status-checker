import SwiftUI

struct SettingsView: View {
    let store: AppStore
    @AppStorage("hideReceipt") private var hide = false
    @AppStorage("language") private var language = "system"
    @AppStorage("caseTimeZone") private var timeZone = "local"
    var body: some View {
        NavigationStack {
            ScrollViewReader { reader in
                Form {
                    Section {
                        Picker("Show cases from", selection: Binding(get: { store.selectedAccount }, set: { store.selectedAccount = $0 })) {
                            Text("All accounts").tag(nil as UUID?)
                            ForEach(store.accounts) { Text($0.name).tag(Optional($0.id)) }
                        }
                        ForEach(store.accounts) { account in
                            HStack {
                                Button(account.name) { store.beginSignIn(account) }
                                Spacer()
                                Button(role: .destructive) { Task { await store.remove(account) } } label: { Image(systemName: "trash") }
                            }
                        }
                        Button("Add USCIS account") { store.beginSignIn() }
                    } header: { SettingsSectionHeader("Accounts") }
                    Section {
                        PriorityProfileFields()
                    } header: { SettingsSectionHeader("Priority Profile") }.id("priority-profile")
                    Section {
                        Picker("Language", selection: $language) { Text("System").tag("system"); Text("English").tag("en"); Text("简体中文").tag("zh-Hans") }
                        Picker("Time zone", selection: $timeZone) {
                            ForEach(CaseDateDisplay.zoneIDs, id: \.self) { zone in Text(CaseDateDisplay.zoneLabel(zone)).tag(zone) }
                        }
                        Toggle("Hide partial case number", isOn: $hide)
                    } header: { SettingsSectionHeader("Preferences") }
                    Section {
                        Text("Add and configure widgets from the Home Screen or Lock Screen widget gallery.").font(.subheadline).foregroundStyle(.secondary)
                    } header: { SettingsSectionHeader("Widgets") }
                }
                .onAppear { if store.settingsFocusPriority { reader.scrollTo("priority-profile", anchor: .top); store.settingsFocusPriority = false } }
            }
            .navigationTitle("Settings").navigationBarTitleDisplayMode(.large)
            .background(NativeBackStyle().frame(width: 0, height: 0))
            .toolbar { ToolbarItem(placement: .topBarTrailing) { GlassAction(title: "Close", symbol: "xmark") { store.dismissSheet() } }.sharedBackgroundVisibility(.hidden) }
        }.environment(\.locale, Locale(identifier: language == "system" ? Locale.current.identifier : language))
    }
}
struct SettingsSectionHeader: View {
    let title: LocalizedStringKey
    init(_ title: LocalizedStringKey) { self.title = title }
    var body: some View { Text(title).font(.title3.bold()).foregroundStyle(.primary).textCase(nil).frame(maxWidth: .infinity, alignment: .leading).listRowInsets(EdgeInsets(top: 10, leading: 0, bottom: 6, trailing: 0)) }
}
