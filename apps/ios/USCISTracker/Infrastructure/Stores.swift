import Foundation
import SwiftUI

@MainActor @Observable final class AppStore {
    private var workspace = CaseWorkspace()
    var accounts: [Account] { workspace.accounts }
    var cases: [CaseRecord] { workspace.records }
    var bulletin: BulletinSnapshot?
    var error: String?
    var selectedAccount: UUID?
    var refreshing = false
    var bulletinRefreshing = false
    var officialRefreshing = false
    var officialRefreshError: String?
    let officialPages = BulletinWebCoordinator()
    private let officialRepository = OfficialBulletinRepository()
    private let officialRefresh = OfficialRefreshOperation()
    var bulletinSyncedAt: Date?
    var bulletinOrigin: BulletinOrigin?
    var bulletinError: String?
    var settingsFocusPriority = false
    var sheet: AppSheet?
    var loginError: String?
    var loginProgress = "Waiting for USCIS sign-in and verification…"
    private var pendingAutomaticSync: UUID?
    private var loginQueue: [Account] = []
    let sessions = OfficialSessionCoordinator()
    private let cache: URL
    private let bulletinCache: URL
    private let bulletinRepository = LiveBulletinRepository()
    private var bulletinAttempt: Date?
    private var isUIInspection: Bool {
#if UI_INSPECTION && targetEnvironment(simulator)
        true
#else
        false
#endif
    }
    init() {
        let folder = URL.applicationSupportDirectory.appending(path: "USCISTracker", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        cache = folder.appending(path: "official-cases-v2.json")
        bulletinCache = folder.appending(path: "network-bulletin-v2.json")
#if UI_INSPECTION && targetEnvironment(simulator)
        UIInspectionBootstrap.configurePreferences()
        do { workspace = try UIInspectionBootstrap.workspace() }
        catch { self.error = "Unable to load the supplied UI inspection response: " + error.localizedDescription }
        // Visual inspection reuses only its own previously downloaded public data.
        if let data = try? Data(contentsOf: bulletinCache), let saved = try? JSONDecoder().decode(FetchedBulletin.self, from: data), saved.schemaVersion == 2 {
            bulletin = saved.snapshot; bulletinSyncedAt = saved.checkedAt; bulletinOrigin = saved.origin
        }
        return
#endif
        // Legacy accounts, cases.json and bulletin.json had no verifiable source marker.
        // Start this namespace empty; a successful official login/network fetch fills it.
        if let data = try? Data(contentsOf: cache), let saved = try? JSONDecoder().decode(CaseWorkspace.self, from: data), (try? saved.validate()) != nil { workspace = saved }
        sessions.restoreAccess(workspace.sessionAccess ?? CaseSessionAccess())
        if let data = try? Data(contentsOf: bulletinCache), let saved = try? JSONDecoder().decode(FetchedBulletin.self, from: data), saved.schemaVersion == 2 {
            bulletin = saved.snapshot; bulletinSyncedAt = saved.checkedAt; bulletinOrigin = saved.origin
            // Upgrade old caches once to acquire date metadata; subsequent launches
            // reuse the persisted five-minute network-check window.
            bulletinAttempt = saved.snapshot.historyMetadata == nil ? nil : saved.checkedAt
        }
        sessions.onProgress = { [weak self] id, text in
            guard let self, case .signIn(let account) = self.sheet, account.id == id else { return }
            self.loginProgress = text
        }
        sessions.onReady = { [weak self] id in self?.automaticSync(id) }

    }
    var visibleCases: [CaseRecord] { cases.filter { selectedAccount == nil || $0.accountID == selectedAccount }.enumerated().sorted { a, b in
        let first = a.element.isPinned ?? false, second = b.element.isPinned ?? false
        return first == second ? a.offset < b.offset : first
    }.map(\.element) }
    func showPrioritySettings() { settingsFocusPriority = true; sheet = .settings }
    func togglePin(_ recordID: String) { workspace.togglePin(recordID); save() }
    func beginSignIn(_ existing: Account? = nil) { guard !isUIInspection else { return }; requestLogin(existing ?? workspace.draft(), verification: false) }
    func restartLogin(_ account: Account) {
        guard isCurrentLogin(account.id) else { return }
        loginError = nil; sessions.prepareLogin(for: account.id, verification: false)
    }
    private func requestLogin(_ account: Account, verification: Bool) {
        if case .signIn(let current) = sheet {
            if current.id == account.id { return }
            if !loginQueue.contains(where: { $0.id == account.id }) { loginQueue.append(account) }
            return
        }
        error = nil; loginError = nil; loginProgress = "Waiting for USCIS sign-in and verification…"
        sessions.prepareLogin(for: account.id, verification: verification)
        sheet = .signIn(account)
    }
    private func automaticSync(_ id: UUID) {
        guard case .signIn(let account) = sheet, account.id == id else { return }
        if refreshing { pendingAutomaticSync = id; return }
        Task { [weak self] in
            guard let self, case .signIn(let current) = self.sheet, current.id == id else { return }
            await self.syncFromLogin(account)
        }
    }
    private func finishCaseRefresh() {
        refreshing = false
        if let id = pendingAutomaticSync { pendingAutomaticSync = nil; automaticSync(id) }
    }
    func dismissSheet() {
        if case .signIn(let account) = sheet { sessions.stopAutomation(account.id) }
        pendingAutomaticSync = nil
        if case .signIn(let candidate) = sheet, !accounts.contains(where: { $0.id == candidate.id }) { Task { await sessions.remove(candidate.id) } }
        sheet = nil; loginQueue = []; loginError = nil
    }
    func remove(_ account: Account) async {
        workspace.remove(account.id); if selectedAccount == account.id { selectedAccount = nil }
        await sessions.remove(account.id); save()
    }
    func refresh(_ account: Account? = nil) async {
        guard !isUIInspection else { return }
        guard !refreshing else { return }
        // Foreground activation while MFA is open must not restart the login
        // flow or retry its APIs. The existing login workflow owns recovery.
        if case .signIn = sheet { return }
        let selected = account.map { [$0] } ?? accounts
        guard !selected.isEmpty else { beginSignIn(); return }
        refreshing = true; error = nil; defer { finishCaseRefresh() }
        var failures: [String] = []
        for a in selected {
            guard accounts.contains(where: { $0.id == a.id }) else { continue }
            guard workspace.sessionAccess?.canRead(a.id) != false else {
                requestLogin(a, verification: false)
                continue
            }
            do {
                let records = try await sessions.readCases(for: a.id)
                guard accounts.contains(where: { $0.id == a.id }) else { continue }
                try workspace.confirm(a, records: records)
            } catch let reason as SessionFailure where reason == .signIn || reason == .verification {
                if accounts.contains(where: { $0.id == a.id }) {
                    if reason == .signIn { workspace.suspendSession(a.id) }
                    requestLogin(a, verification: reason == .verification)
                }
            } catch { if accounts.contains(where: { $0.id == a.id }) { failures.append(a.name + ": " + error.localizedDescription) } }
        }
        save(); if !failures.isEmpty { error = failures.joined(separator: "\n") }
    }
    private func isCurrentLogin(_ id: UUID) -> Bool { if case .signIn(let active) = sheet { return active.id == id }; return false }
    func syncFromLogin(_ account: Account) async {
        guard !refreshing, isCurrentLogin(account.id) else { return }; refreshing = true; loginError = nil; defer { finishCaseRefresh() }
        do {
            let records = try await sessions.readCases(for: account.id)
            guard isCurrentLogin(account.id) else { return }
            try workspace.confirm(account, records: records); try persist(); publishWidgetSnapshot()
            if loginQueue.isEmpty { sheet = nil }
            else { let next = loginQueue.removeFirst(); sessions.prepareLogin(for: next.id, verification: false); sheet = .signIn(next) }
        } catch let reason as SessionFailure where reason == .signIn || reason == .verification {
            guard isCurrentLogin(account.id) else { return }
            if reason == .signIn { workspace.suspendSession(account.id) }
            save(); sessions.stopAutomation(account.id)
            loginError = reason.localizedDescription
        } catch { if isCurrentLogin(account.id) { loginError = error.localizedDescription } }
    }
    private func persist() throws { guard !isUIInspection else { return }; try JSONEncoder().encode(workspace).write(to: cache, options: [.atomic, .completeFileProtection]) }
    func save() { defer { publishWidgetSnapshot() }; do { try persist() } catch { self.error = error.localizedDescription } }
    func cancelOfficialRefresh() { officialRefresh.cancel(); officialPages.cancel() }
    func refreshOfficialBulletin() async {
        guard !officialRefreshing else { return }
        officialRefreshing = true; officialRefreshError = nil
        await officialRefresh.run { [weak self] in
            guard let self else { return }
            defer { self.officialRefreshing = false; self.officialPages.finish() }
            do {
                let snapshot = try await self.officialRepository.refresh(current: self.bulletin) { [officialPages = self.officialPages] url in try await officialPages.document(url) }
                try Task.checkCancellation()
                let updated = self.bulletin?.merging(snapshot) ?? snapshot
                let fetched = FetchedBulletin(snapshot: updated, origin: .official, checkedAt: Date())
                try JSONEncoder().encode(fetched).write(to: self.bulletinCache, options: [.atomic, .completeFileProtection])
                self.bulletin = updated; self.bulletinSyncedAt = fetched.checkedAt; self.bulletinOrigin = .official; self.bulletinError = nil
                self.publishWidgetSnapshot()
            } catch is CancellationError { self.officialRefreshError = OfficialBulletinError.cancelled.localizedDescription }
            catch { self.officialRefreshError = error.localizedDescription }
        }
    }
    func refreshBulletin(force: Bool = false) async {
        guard !bulletinRefreshing else { return }
        guard BulletinFreshness.shouldRefresh(checkedAt: bulletinAttempt, force: force) else { return }
        bulletinRefreshing = true; bulletinAttempt = Date(); defer { bulletinRefreshing = false }
        do {
            let fetched = try await bulletinRepository.refresh(current: bulletin)
            let updated = bulletin?.merging(fetched.snapshot) ?? fetched.snapshot
            let origin: BulletinOrigin = updated.locallyVerifiedMonths?.contains(updated.latest) == true ? .official : fetched.origin
            let cached = FetchedBulletin(snapshot: updated, origin: origin, checkedAt: fetched.checkedAt)
            try JSONEncoder().encode(cached).write(to: bulletinCache, options: [.atomic, .completeFileProtection])
            bulletin = updated; bulletinSyncedAt = fetched.checkedAt; bulletinOrigin = origin; bulletinError = nil
        } catch { bulletinError = "Unable to fetch live bulletin data. Pull down to try again." }
    }
}
