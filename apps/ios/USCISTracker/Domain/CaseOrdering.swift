import Foundation

enum CaseSortField: String, CaseIterable {
    case receipt, updated, status
    var title: String { switch self { case .receipt: "Receive Date"; case .updated: "Last Update"; case .status: "Status" } }
}
enum CaseSort: String, CaseIterable {
    case receiptNewest, receiptOldest, updateNewest, updateOldest, stageForward, stageReverse
    var field: CaseSortField { switch self { case .receiptNewest, .receiptOldest: .receipt; case .updateNewest, .updateOldest: .updated; case .stageForward, .stageReverse: .status } }
    var descending: Bool { self == .receiptNewest || self == .updateNewest || self == .stageReverse }
    var title: String { field.title }
    func selecting(_ selected: CaseSortField) -> CaseSort {
        let reverse = selected == field ? !descending : selected != .status
        switch selected { case .receipt: return reverse ? .receiptNewest : .receiptOldest; case .updated: return reverse ? .updateNewest : .updateOldest; case .status: return reverse ? .stageReverse : .stageForward }
    }
}
enum CaseOrdering {
    static func sorted(_ records: [CaseRecord], by sort: CaseSort) -> [CaseRecord] {
        let values = records.enumerated().map { index, record in (index, record, CasePresentation(record: record)) }
        return values.sorted { a, b in
            if (a.1.isPinned == true) != (b.1.isPinned == true) { return a.1.isPinned == true }
            if sort.field == .status {
                if a.2.phase != b.2.phase { return sort.descending ? a.2.phase.rawValue > b.2.phase.rawValue : a.2.phase.rawValue < b.2.phase.rawValue }
            } else {
                let x = sort.field == .receipt ? a.2.filingDate : a.2.updatedDate
                let y = sort.field == .receipt ? b.2.filingDate : b.2.updatedDate
                if x != y {
                    guard let x else { return false }; guard let y else { return true }
                    return sort.descending ? x > y : x < y
                }
            }
            return a.0 < b.0
        }.map { $0.1 }
    }
}
