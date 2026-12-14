// Adapted from uscis-tracker/uscis-tracker.github.io (MIT).
// Copyright (c) 2026 uscis-tracker. See third-party/uscis-tracker/LICENSE.txt.
// Source main.js SHA-256: fa394029bbecc739d1239a71f6f260a79a5c7278ba94f5e06a6195d12e20f0dc
import Foundation

enum EventCategory: String, Sendable { case receipt, checks, interview, processing, hold, approved, card, rfe, denied, closed, unknown }
struct EventMeaning: Sendable { var title: String; var detail: String; var category: EventCategory }
enum USCISCodebook {
    static let entries: [String: EventMeaning] = [
        "IAF": EventMeaning(title: "Receipt Letter Emailed", detail: "Application receipt notice generated and emailed. USCIS has officially accepted the case into the ELIS system and assigned a receipt number.", category: .receipt),
        "IAA": EventMeaning(title: "Receipt Notice Sent (Mail)", detail: "A physical receipt notice has been mailed, confirming USCIS received the application.", category: .receipt),
        "IAAA": EventMeaning(title: "Receipt Notice with I-89 Request", detail: "Receipt notice sent along with a request for I-89 processing.", category: .receipt),
        "IAB": EventMeaning(title: "Modified Receipt Notice 1 Sent", detail: "A modified receipt notice (type 1) has been sent to the applicant.", category: .receipt),
        "IAC": EventMeaning(title: "Modified Receipt Notice 2 Sent", detail: "A modified receipt notice (type 2) has been sent to the applicant.", category: .receipt),
        "IAD": EventMeaning(title: "Fee Collected Elsewhere Receipt", detail: "Receipt notice sent indicating the filing fee was collected at an alternate location.", category: .receipt),
        "AALB": EventMeaning(title: "Received at Lockbox Facility", detail: "Application package received and logged at the USCIS lockbox facility.", category: .receipt),
        "FTA0": EventMeaning(title: "Database Checks Received", detail: "USCIS has received results from background database checks (FBI, biometrics, name checks, etc.). This is a routine and expected step in the adjudication pipeline.", category: .checks),
        "FTA1": EventMeaning(title: "Database Checks Received", detail: "Follow-up background database check results received — typically occurs as a part of supervisory final adjudication review. In addition, USCIS is actively reviewing your Form I-485, Application to Register Permanent Residence or Adjust Status. The record shows that nothing is outstanding at this time. USCIS will let you know if they need anything from you.", category: .checks),
        "FSA0": EventMeaning(title: "Database Checks Requested", detail: "USCIS has initiated a request for background database checks from relevant federal agencies.", category: .checks),
        "FN": EventMeaning(title: "Fingerprint / Agency Checks Ordered", detail: "Fingerprinting and background agency checks have been ordered as part of standard adjudication.", category: .checks),
        "FNA": EventMeaning(title: "Fingerprint Appointment Notice Ordered", detail: "A biometrics (fingerprint) appointment notice has been ordered and will be mailed to the applicant.", category: .checks),
        "FNB": EventMeaning(title: "Fingerprints Taken at ASC", detail: "The applicant's biometrics (fingerprints, photo, signature) have been collected at a USCIS Application Support Center.", category: .checks),
        "FNC": EventMeaning(title: "FD-258 Sent to FBI", detail: "The fingerprint card has been submitted to the FBI for background check processing.", category: .checks),
        "FNG": EventMeaning(title: "Fingerprint Processing Complete — Match", detail: "FBI fingerprint processing is complete; a matching record was identified in FBI databases.", category: .checks),
        "FNH": EventMeaning(title: "Fingerprint Processing Complete — No Match", detail: "FBI fingerprint processing is complete with no matching record found (clear result).", category: .checks),
        "QAA": EventMeaning(title: "FBI Name Check — No Record", detail: "FBI name check returned No Record (NR) — the background name check screening cleared with no derogatory information.", category: .checks),
        "QAB": EventMeaning(title: "FBI Name Check — Pending", detail: "FBI name check is currently In Process (IP) — awaiting results from the FBI.", category: .checks),
        "QAE": EventMeaning(title: "FBI Name Check — Positive Response", detail: "FBI name check returned a positive response (PR). Additional review or security procedures may be required before adjudication continues.", category: .checks),
        "HC": EventMeaning(title: "Investigative Report Received", detail: "USCIS has received an investigative report or results from agency background checks.", category: .checks),
        "FH": EventMeaning(title: "Placed in Interview Queue", detail: "The case has been placed in the interview scheduling queue for a future appointment.", category: .interview),
        "FHB": EventMeaning(title: "Ready for Interview Scheduling", detail: "The case is fully ready and marked eligible to be scheduled for an interview.", category: .interview),
        "FI": EventMeaning(title: "Interview Force-Scheduled", detail: "The interview has been force-scheduled outside the standard queue process.", category: .interview),
        "FJ": EventMeaning(title: "Interview Scheduled / Notice Ordered", detail: "An interview has been formally scheduled and the interview notice has been ordered to be sent to the applicant. This is a major milestone in the I-485 adjudication process.", category: .interview),
        "FM": EventMeaning(title: "Interview Rescheduled", detail: "The interview appointment has been rescheduled to a new date and time.", category: .interview),
        "FL": EventMeaning(title: "Failed to Appear for Interview", detail: "The applicant did not appear for the scheduled interview or ADIT processing appointment.", category: .interview),
        "HG": EventMeaning(title: "Interview Conducted", detail: "The interview has been formally conducted by a USCIS officer. The case is now in post-interview adjudication.", category: .interview),
        "IM": EventMeaning(title: "Interview Notice Sent", detail: "The official interview appointment notice has been sent to the applicant.", category: .interview),
        "FKA": EventMeaning(title: "Interview Descheduled", detail: "The interview has been removed from the schedule.", category: .interview),
        "FKB": EventMeaning(title: "Interview Cancelled (per Request)", detail: "The interview appointment was cancelled based on a formal request.", category: .interview),
        "FT0": EventMeaning(title: "Officer Processing Begun", detail: "An immigration officer has begun actively reviewing and adjudicating the case.", category: .processing),
        "TA": EventMeaning(title: "Pre-Adjudicated — Under Review", detail: "The case has been pre-adjudicated and is currently under supervisory or secondary review prior to final decision.", category: .processing),
        "FR": EventMeaning(title: "Adjudication Hold Lifted", detail: "An adjudication hold previously placed on the case has been lifted; processing has resumed.", category: .processing),
        "FT": EventMeaning(title: "Processing Hold Lifted", detail: "A processing hold on this case has been lifted.", category: .processing),
        "FS": EventMeaning(title: "Adjudication Hold Placed", detail: "An adjudication hold has been placed, temporarily pausing any decision-making on this case.", category: .hold),
        "KA": EventMeaning(title: "Supervisory Hold Placed", detail: "A supervisory hold has been placed on the case. A USCIS supervisor must review and clear this hold before any further action is taken.", category: .hold),
        "KBA": EventMeaning(title: "Supervisory Hold Cleared — Confirmed", detail: "The supervisory hold has been cleared and the proposed action has been confirmed by the supervisor. Processing can now continue.", category: .hold),
        "KBB": EventMeaning(title: "Supervisory Hold Cleared — Cancelled", detail: "The supervisory hold was cleared, but the originally proposed action was cancelled.", category: .hold),
        "KC": EventMeaning(title: "Quality Review Hold Placed", detail: "A quality review hold has been placed to ensure accuracy before the case moves forward.", category: .hold),
        "KDA": EventMeaning(title: "Quality Review Hold Cleared — Confirmed", detail: "Quality review hold has been cleared and the action confirmed.", category: .hold),
        "FLS": EventMeaning(title: "Sent to Law Enforcement Support Center", detail: "The case has been referred to the Law Enforcement Support Center (LESC) for law enforcement verification.", category: .hold),
        "FLR": EventMeaning(title: "Returned from Law Enforcement Support Center", detail: "The case has been returned from LESC following their review. Processing can now resume.", category: .hold),
        "DA": EventMeaning(title: "Application APPROVED / Notice Ordered", detail: "The application has been APPROVED by USCIS. An official approval notice has been ordered.", category: .approved),
        "DH": EventMeaning(title: "Approved on Service Motion", detail: "The application has been approved by USCIS on an internal service motion.", category: .approved),
        "IEA": EventMeaning(title: "Approval Notice Sent", detail: "An official approval notice has been mailed to the applicant.", category: .approved),
        "IEE": EventMeaning(title: "Approval Letter Emailed", detail: "An approval letter has been emailed to the applicant. The case has been successfully approved.", category: .approved),
        "IEC": EventMeaning(title: "Welcome Notice Sent", detail: "A welcome notice has been sent — this typically confirms that Lawful Permanent Resident (LPR / Green Card) status has been officially granted.", category: .approved),
        "H008": EventMeaning(title: "Case Approved", detail: "The USCIS event code H008 signifies that a case, particularly Form I-485 (Application to Register Permanent Residence or Adjust Status), has been approved. The case has been adjudicated and the green card is being processed.", category: .approved),
        "LAA": EventMeaning(title: "Card Request Sent to Production", detail: "A Green Card production request has been transmitted to the ICPS card print server.", category: .card),
        "LDA": EventMeaning(title: "Green Card Produced", detail: "The Permanent Resident Card (Green Card) has been successfully produced.", category: .card),
        "LEA": EventMeaning(title: "Green Card Mailed to Applicant", detail: "The Green Card has been mailed to the address on file. Expected delivery within 7–10 business days.", category: .card),
        "MO": EventMeaning(title: "EAD Not Produced — Adjustment Granted", detail: "An Employment Authorization Document was not produced because the Adjustment of Status has been granted. The Green Card replaces EAD authorization.", category: .card),
        "IKA": EventMeaning(title: "Initial Evidence Request Ordered", detail: "IKA event refers to that USCIS has sent a request for initial evidence (RFE) for your Form I-485, Application to Register Permanent Residence or Adjust Status.  USCIS requires additional supporting documentation before a decision can be issued. Once you submit the response to this RFE, USCIS will resume the case processing to progress further.", category: .rfe),
        "FBA": EventMeaning(title: "Initial Evidence Request Ordered", detail: "A Request for Evidence (RFE) has been ordered. USCIS requires additional supporting documentation before a decision can be issued.", category: .rfe),
        "FBB": EventMeaning(title: "Additional Evidence Request Ordered", detail: "A second or additional Request for Evidence has been ordered.", category: .rfe),
        "IK": EventMeaning(title: "Request for Additional Evidence Sent", detail: "A Request for Evidence (RFE) has been sent by mail. You must respond with the required documentation by the stated deadline.", category: .rfe),
        "HA": EventMeaning(title: "RFE Response Received by USCIS", detail: "USCIS has received and recorded your response to the Request for Evidence. Adjudication will now continue.", category: .rfe),
        "EA": EventMeaning(title: "Denial Notice Ordered", detail: "A denial notice has been formally ordered for this case.", category: .denied),
        "IFA": EventMeaning(title: "Denial Notice Sent", detail: "An official denial notice has been mailed to the applicant.", category: .denied),
        "FE": EventMeaning(title: "Intent to Deny Ordered (NOID)", detail: "A Notice of Intent to Deny (NOID) has been ordered. The applicant will have an opportunity to respond before a final denial is issued.", category: .denied),
        "II": EventMeaning(title: "Notice of Intent to Deny Sent (NOID)", detail: "A Notice of Intent to Deny (NOID) has been sent. You should carefully review and respond within the stated time period.", category: .denied),
        "EX": EventMeaning(title: "System Closure", detail: "The case record has been closed in the USCIS ELIS system.", category: .closed),
        "EN": EventMeaning(title: "Case Terminated", detail: "The case has been terminated; the applicant may have acquired immigration status through other means.", category: .closed),
        "EZ": EventMeaning(title: "Administrative Close", detail: "The case has been administratively closed by USCIS.", category: .closed),
    ]
    static func meaning(_ code: String, form: String, formName: String = "") -> EventMeaning {
        if code == "SA" { return EventMeaning(title: "Approval of " + (formName.isEmpty ? form : formName), detail: "An approval event was recorded for this application.", category: .approved) }
        guard var value = entries[code] else { return EventMeaning(title: "USCIS event " + code, detail: "No interpretation is available for this USCIS event code. The original record is preserved.", category: .unknown) }
        let card = form == "I-485" ? "Green Card" : form == "I-765" ? "EAD Card" : form == "I-131" ? "Travel Document" : "Document/Card"
        value.title = value.title.replacingOccurrences(of: "Green Card", with: card)
        value.detail = value.detail.replacingOccurrences(of: "The Permanent Resident Card (Green Card)", with: "The " + card).replacingOccurrences(of: "Green Card", with: card, options: .caseInsensitive).replacingOccurrences(of: "particularly Form I-485 (Application to Register Permanent Residence or Adjust Status)", with: "for Form " + form)
        // Keep the code meaning; avoid inferring an imminent decision or interview waiver.
        if code == "FTA1" { value.detail = "Follow-up database check results were recorded. This code alone does not confirm that all checks are complete or that a decision is imminent." }
        if code == "FJ" { value.detail = "An interview scheduling event and notice order were recorded. Check the official appointment notice for its date and instructions." }
        return value
    }
}

extension USCISCodebook {
    static let license = """
    MIT License
    
    Copyright (c) 2026 uscis-tracker
    
    Permission is hereby granted, free of charge, to any person obtaining a copy
    of this software and associated documentation files (the "Software"), to deal
    in the Software without restriction, including without limitation the rights
    to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
    copies of the Software, and to permit persons to whom the Software is
    furnished to do so, subject to the following conditions:
    
    The above copyright notice and this permission notice shall be included in all
    copies or substantial portions of the Software.
    
    THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
    IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
    FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
    AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
    LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
    OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
    SOFTWARE.
    """
}
