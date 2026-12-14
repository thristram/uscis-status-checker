import Foundation

enum PriorityState: String, Sendable { case waiting, filingOpen, filingClosed, ready, unconfirmed, unavailable }
struct PriorityAssessment: Sendable {
    let state: PriorityState
    let title: String
    let explanation: String
    init(pd: String, a: String?, b: String?, filingChart: String?) {
        guard CalendarDate.parse(pd) != nil else { state = .unconfirmed; title = "Set Up Your Priority Date"; explanation = "Add your category, country and priority date in Settings."; return }
        let currentA = CalendarDate.eligible(pd: pd, cutoff: a), currentB = CalendarDate.eligible(pd: pd, cutoff: b)
        if currentA {
            state = .ready; title = currentB ? "Tables A and B Are Current" : "Table A Is Current"
            explanation = "Your date meets the final action cutoff. Filing and approval can proceed when all other requirements are met."
        } else if currentB {
            if filingChart == "dates_for_filing" {
                state = .filingOpen; title = "Table B Is Current"
                explanation = "USCIS is accepting Table B this month. You can submit Form I-485 if you meet the other requirements; approval awaits Table A."
            } else if filingChart == "final_action" {
                state = .filingClosed; title = "Table B Is Current, but Closed for Filing"
                explanation = "USCIS is using Table A this month, so Table B does not allow a new I-485 filing. Already-filed applications can remain pending."
            } else {
                state = .unconfirmed; title = "Table B Is Current · Filing Rule Unconfirmed"
                explanation = "The current USCIS filing-chart rule has not been verified. Confirm it before submitting Form I-485."
            }
        } else if a == nil || b == nil || a == "U" || b == "U" {
            state = .unavailable; title = "Dates Are Not Available"
            explanation = "One or both tables are unavailable or missing for your category. Check the current official bulletin."
        } else {
            state = .waiting; title = "Your Priority Date Is Not Current"
            explanation = "Neither Table A nor Table B has reached your priority date. Wait for the cutoff dates to advance."
        }
    }
}
extension BulletinSnapshot {
    func currentMonth(now: Date = Date()) -> String { String(CalendarDate.today(now: now).prefix(7)) }
}
