#if UI_INSPECTION && targetEnvironment(simulator)
import Foundation

// Compiled only by the separately identified, Simulator-only inspection target.
// Uses wholly synthetic data. Never load a user's case payload into a build.
enum UIInspectionBootstrap {
    static func workspace() throws -> CaseWorkspace {
        let data = Data(#"{"data":{"receiptNumber":"TST0000000001","formType":"I-765","formName":"Synthetic Test Application","applicantName":"Example Applicant","submissionDate":"2000-01-01","updatedAt":"2000-01-02","events":[{"receiptNumber":"TST0000000001","eventId":"synthetic-event-1","eventCode":"IAF","eventDateTime":"2000-01-01"}]}}"#.utf8)
        let payload = try JSONDecoder().decode(JSONValue.self, from: data)
        let account = Account(id: UUID(uuidString: "00000000-0000-4000-8000-000000000001")!, name: "Synthetic UI inspection")
        var workspace = CaseWorkspace()
        try workspace.confirm(account, records: [CaseRecord(accountID: account.id, payload: payload, fetchedAt: Date())])
        return workspace
    }
    static func configurePreferences() {
        UserDefaults.standard.register(defaults: ["onboarded": true, "category": "EB3", "country": "CN", "pd": "2022-06-15"])
    }
}
#endif
