import Foundation
import WidgetKit

@MainActor extension AppStore {
    func publishWidgetSnapshot() {
#if UI_INSPECTION
        return
#else
        let defaults = UserDefaults.standard
        let order = CaseSort(rawValue: defaults.string(forKey: "caseSort") ?? "") ?? .receiptNewest
        let values = CaseOrdering.sorted(cases, by: order).map { record in
            let presentation = CasePresentation(record: record)
            let tone = presentation.needsAttention ? "yellow" : presentation.stageTitle.contains("Denied") ? "red" : presentation.phase == .decision ? "green" : "blue"
            return WidgetCase(id: record.id, accountID: record.accountID.uuidString, form: record.form, receipt: record.receipt, applicant: record.applicant, status: uiString(presentation.headline), received: String(presentation.filing.1.prefix(10)), updated: presentation.updatedDate, tone: tone, phase: presentation.phase.rawValue, symbol: presentation.symbol, officialDescription: presentation.officialDescription)
        }
        let snapshot = WidgetSnapshot(checkedAt: cases.map(\.fetchedAt).max(), cases: values, accounts: accounts.map { WidgetAccount(id: $0.id.uuidString, name: $0.name) }, hideReceipt: defaults.bool(forKey: "hideReceipt"), language: defaults.string(forKey: "language") ?? "system", timeZone: defaults.string(forKey: "caseTimeZone") ?? "local")
        do { try WidgetSnapshotStore.write(snapshot); WidgetCenter.shared.reloadAllTimelines() }
        catch { /* Missing App Group signing does not affect the private case store. */ }
#endif
    }
}
