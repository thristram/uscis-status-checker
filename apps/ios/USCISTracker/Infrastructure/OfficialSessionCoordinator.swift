import WebKit
import SwiftUI

enum SessionFailure: LocalizedError, Equatable {
    case signIn, verification, noCases, invalidPayload
    var errorDescription: String? { switch self {
    case .signIn: "Complete sign-in on the official USCIS website. The app will open My USCIS and sync automatically."
    case .verification: "Complete the USCIS website verification. Sync will continue automatically."
    case .noCases: "No receipt numbers were found in the loaded account page. Your saved cases are retained."
    case .invalidPayload: "USCIS returned an unexpected response. Saved cases are retained."
    } }
}
@MainActor final class OfficialSessionCoordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
    private var views: [UUID: WKWebView] = [:]
    private var enabled: Set<UUID> = []
    private var workflows: [UUID: Task<Void, Never>] = [:]
    private var generations: [UUID: Int] = [:]
    private var access = CaseSessionAccess()
    func restoreAccess(_ saved: CaseSessionAccess) { access = saved }
    var onReady: ((UUID) -> Void)?
    var onProgress: ((UUID, String) -> Void)?
    func webView(for id: UUID) -> WKWebView {
        if let view = views[id] { return view }
        // The saved account ID is also its stable browser-profile ID. WebKit owns
        // all cookies (including HttpOnly/IdP cookies), local storage and IndexedDB.
        // Never rebuild this from an exported subset of cookies or a fresh UUID.
        let config = WKWebViewConfiguration(); config.websiteDataStore = WKWebsiteDataStore(forIdentifier: id)
        config.applicationNameForUserAgent = "Version/\(UIDevice.current.systemVersion) Mobile/15E148 Safari/604.1"
        let view = WKWebView(frame: .zero, configuration: config); view.navigationDelegate = self; view.uiDelegate = self; view.allowsBackForwardNavigationGestures = true
        // Opening the protected portal lets USCIS restore its saved SSO session.
        // Starting at sign-in used to misclassify every newly created view as expired.
        views[id] = view; view.load(URLRequest(url: PortalFlow.portal)); return view
    }
    func prepareLogin(for id: UUID, verification: Bool) {
        stopAutomation(id); enabled.insert(id)
        let existing = views[id] != nil
        let view = webView(for: id)
        onProgress?(id, "Waiting for USCIS sign-in and verification…")
        // Preserve an in-flight SSO/MFA page and its form state. Reopening the sheet
        // is not a request to erase the trusted browser or start sign-in over.
        if existing, let target = PortalFlow.recoveryURL(current: view.url, isLoading: view.isLoading, verification: verification) {
            view.load(URLRequest(url: target))
        }
        startAutomation(id)
    }
    func stopAutomation(_ id: UUID) { generations[id, default: 0] += 1; enabled.remove(id); workflows[id]?.cancel(); workflows.removeValue(forKey: id) }
    private func startAutomation(_ id: UUID) {
        guard enabled.contains(id), workflows[id] == nil else { return }
        let generation = generations[id, default: 0]
        workflows[id] = Task { [weak self] in
            guard let self else { return }
            defer { if self.generations[id, default: 0] == generation { self.workflows[id] = nil } }
            var routed: [String: Int] = [:]
            for _ in 0..<600 {
                guard !Task.isCancelled, self.generations[id, default: 0] == generation, self.enabled.contains(id), let view = self.views[id] else { return }
                do {
                    if view.isLoading { try await Task.sleep(for: .milliseconds(500)); continue }
                    if let text = try await view.evaluateJavaScript(PortalScripts.probe) as? String, let bytes = text.data(using: .utf8) {
                        let page = try JSONDecoder().decode(PortalSnapshot.self, from: bytes)
                        guard !Task.isCancelled, self.generations[id, default: 0] == generation, self.enabled.contains(id) else { return }
                        switch PortalFlow.next(page) {
                        case .waitForSignIn: self.onProgress?(id, "Waiting for USCIS sign-in and verification…")
                        case .waitForCases: self.onProgress?(id, "Loading your My USCIS case list…")
                        case .navigate(let target):
                            // A probe may finish while USCIS is redirecting into MFA.
                            // Recheck the live URL before any app-driven navigation.
                            guard !view.isLoading, PortalFlow.canAdvance(from: view.url, matching: page) else { break }
                            let count = routed[target.absoluteString, default: 0]
                            if count >= 2 { self.onProgress?(id, "USCIS has not finished opening your account. You can retry sync."); return }
                            routed[target.absoluteString] = count + 1
                            self.onProgress?(id, "Opening My USCIS…")
                            if view.url?.host == "myaccount.uscis.gov" {
                                // Keep the site's SSO click handler (including POST/CSRF) intact.
                                // The script checks MFA again at the exact point of navigation.
                                let clicked = try await view.callAsyncJavaScript(PortalScripts.openObservedLink, arguments: ["targetURL": target.absoluteString], in: nil, contentWorld: .page) as? Bool ?? false
                                if !clicked { routed[target.absoluteString] = count; self.onProgress?(id, "Waiting for USCIS sign-in and verification…") }
                            } else { view.load(URLRequest(url: target)) }
                        case .synchronize:
                            guard !view.isLoading, view.url?.host == "my.uscis.gov", PortalFlow.canAdvance(from: view.url, matching: page) else { break }
                            self.access.authenticated(id)
                            self.enabled.remove(id); self.onProgress?(id, "Syncing your USCIS cases…"); self.onReady?(id); return
                        }
                    }
                    try await Task.sleep(for: .milliseconds(500))
                } catch is CancellationError { return }
                catch { try? await Task.sleep(for: .milliseconds(800)) }
            }
            self.onProgress?(id, "Automatic sign-in is waiting. Finish verification or retry sync.")
        }
    }
    func readCases(for id: UUID) async throws -> [CaseRecord] {
        guard access.canRead(id) else { throw SessionFailure.signIn }
        do { return try await readAuthenticatedCases(for: id) }
        catch let failure as SessionFailure where failure == .signIn || failure == .verification {
            if failure == .signIn { access.suspend(id) }
            stopAutomation(id); throw failure
        }
    }
    // Bounded page/SSO recovery, with zero case API calls until the protected
    // portal is ready. A slow/failed navigation is not proof of expired cookies.
    private func restorePortal(_ view: WKWebView) async throws {
        let deadline = Date().addingTimeInterval(20)
        var routed: [String: Int] = [:]
        while Date() < deadline {
            try Task.checkCancellation()
            if view.isLoading { try await Task.sleep(for: .milliseconds(200)); continue }
            guard let url = view.url, PortalFlow.allowed(url.absoluteString) != nil else { throw SessionFailure.invalidPayload }
            guard let text = try await view.evaluateJavaScript(PortalScripts.probe) as? String, let bytes = text.data(using: .utf8) else { throw SessionFailure.invalidPayload }
            let page = try JSONDecoder().decode(PortalSnapshot.self, from: bytes)
            guard !view.isLoading, view.url == url, page.origin == url.scheme! + "://" + url.host!, page.path == url.path else { continue }
            if PortalFlow.isAuthenticationPath(url.path) { throw SessionFailure.signIn }
            if page.blocked { throw SessionFailure.verification }
            switch PortalFlow.next(page) {
            case .synchronize: return
            case .waitForCases:
                if url.host == "my.uscis.gov" { return } // The reader waits for case cards to render.
            case .navigate(let target):
                guard routed[target.absoluteString, default: 0] < 2 else { throw URLError(.timedOut) }
                if url.host == "myaccount.uscis.gov" {
                    let clicked = try await view.callAsyncJavaScript(PortalScripts.openObservedLink, arguments: ["targetURL": target.absoluteString], in: nil, contentWorld: .page) as? Bool ?? false
                    if clicked { routed[target.absoluteString, default: 0] += 1 }
                } else {
                    routed[target.absoluteString, default: 0] += 1
                    view.load(URLRequest(url: target))
                }
            case .waitForSignIn: break
            }
            try await Task.sleep(for: .milliseconds(200))
        }
        throw URLError(.timedOut)
    }
    private func readAuthenticatedCases(for id: UUID) async throws -> [CaseRecord] {
        let view = webView(for: id)
        try await restorePortal(view)
        guard views[id] === view else { throw SessionFailure.invalidPayload }
        guard let text = try await view.callAsyncJavaScript(PortalScripts.cases, arguments: [:], in: nil, contentWorld: .page) as? String, let bytes = text.data(using: .utf8) else { throw SessionFailure.invalidPayload }
        let root = try JSONDecoder().decode(JSONValue.self, from: bytes)
        if root["error"].text == "signIn" { throw SessionFailure.signIn }
        if root["error"].text == "verification" { throw SessionFailure.verification }
        if root["error"].text == "noCases" { throw SessionFailure.noCases }
        if !root["error"].text.isEmpty { throw SessionFailure.invalidPayload }
        let result = root["records"].items.map { payload in
            var record = CaseRecord(accountID: id, payload: payload, fetchedAt: Date())
            let status = root["portalStatuses"][record.receipt].text, source = root["sourceURL"].text
            if !status.isEmpty, PortalFlow.allowed(source)?.host == "my.uscis.gov" { record.portalStatus = PortalStatus(text: status, sourceURL: source, capturedAt: record.fetchedAt) }
            let statusPayload = root["caseStatuses"][record.receipt]
            if statusPayload["data"]["receiptNumber"].text == record.receipt { record.officialStatus = OfficialCaseStatus(payload: statusPayload, fetchedAt: record.fetchedAt) }
            return record
        }
        guard !result.isEmpty else { throw SessionFailure.invalidPayload }; return result
    }
    func remove(_ id: UUID) async { stopAutomation(id); access.authenticated(id); views[id]?.stopLoading(); views.removeValue(forKey: id); try? await WKWebsiteDataStore.remove(forIdentifier: id) }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { if let id = views.first(where: { $0.value === webView })?.key { startAutomation(id) } }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url else { return .cancel }
        return url.scheme == "https" || url.absoluteString == "about:blank" ? .allow : .cancel
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil, navigationAction.request.url?.scheme == "https" { webView.load(navigationAction.request) }
        return nil
    }
}
struct OfficialWebView: UIViewRepresentable {
    let view: WKWebView
    func makeUIView(context: Context) -> WKWebView { view }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
