import Foundation

// Only the current official-session adapter can commit records. Old, unmarked caches
// and incomplete sign-in drafts are never loaded into this versioned workspace.
struct CaseWorkspace: Codable, Sendable {
    private(set) var schemaVersion = 2
    private(set) var sourceOrigin = "https://my.uscis.gov"
    private(set) var accounts: [Account] = []
    private(set) var records: [CaseRecord] = []
    private(set) var sessionAccess: CaseSessionAccess? = nil
    mutating func suspendSession(_ id: UUID) { guard accounts.contains(where: { $0.id == id }) else { return }; var access = sessionAccess ?? CaseSessionAccess(); access.suspend(id); sessionAccess = access }
    func draft() -> Account { Account(id: UUID(), name: "USCIS \(accounts.count + 1)") }
    mutating func confirm(_ account: Account, records incoming: [CaseRecord]) throws {
        guard !incoming.isEmpty, incoming.allSatisfy({ $0.accountID == account.id && Self.validReceipt($0.receipt) && !$0.form.isEmpty }) else { throw CaseWorkspaceError.invalidRecords }
        let merged = incoming.map { fresh -> CaseRecord in
            guard let previous = records.first(where: { $0.accountID == fresh.accountID && $0.receipt == fresh.receipt }) else { return fresh }
            var value = fresh
            value.silentUpdates = previous.silentUpdates
            value.isPinned = previous.isPinned
            value.officialStatus = fresh.officialStatus ?? previous.officialStatus
            let old = CasePresentation(record: previous), new = CasePresentation(record: fresh)
            if old.rawEvents == new.rawEvents, old.updated.1 != new.updated.1, let newer = new.updatedDate, newer > (old.updatedDate ?? .distantPast) {
                var touches = value.silentUpdates ?? []
                if !touches.contains(where: { $0.timestamp == new.updated.1 }) { touches.append(CaseTouch(timestamp: new.updated.1, observedAt: fresh.fetchedAt)) }
                value.silentUpdates = Array(touches.suffix(100))
            }
            return value
        }
        records.removeAll { $0.accountID == account.id }; records += merged
        if !accounts.contains(where: { $0.id == account.id }) { accounts.append(account) }
        sessionAccess?.authenticated(account.id)
    }
    mutating func togglePin(_ recordID: String) { if let index = records.firstIndex(where: { $0.id == recordID }) { records[index].isPinned = !(records[index].isPinned ?? false) } }
    mutating func remove(_ id: UUID) { accounts.removeAll { $0.id == id }; records.removeAll { $0.accountID == id }; sessionAccess?.authenticated(id) }
    func validate() throws {
        guard schemaVersion == 2, sourceOrigin == "https://my.uscis.gov", Set(accounts.map(\.id)).count == accounts.count,
              records.allSatisfy({ record in accounts.contains { $0.id == record.accountID } && Self.validReceipt(record.receipt) && !record.form.isEmpty }),
              accounts.allSatisfy({ account in records.contains { $0.accountID == account.id } }) else { throw CaseWorkspaceError.invalidRecords }
    }
    static func validReceipt(_ value: String) -> Bool { value.range(of: "^[A-Z]{3}[0-9]{10}$", options: .regularExpression) != nil }
}
enum CaseWorkspaceError: Error { case invalidRecords }

enum AppSheet: Identifiable, Equatable {
    case settings, signIn(Account)
    var id: String { switch self { case .settings: "settings"; case .signIn(let a): "sign-in-" + a.id.uuidString } }
}
