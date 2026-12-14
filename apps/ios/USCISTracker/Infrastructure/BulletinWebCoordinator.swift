import WebKit
import SwiftUI

// A public-only browser session, separate from every USCIS account session.
@MainActor @Observable final class BulletinWebCoordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
    private(set) var view: WKWebView?
    private(set) var needsVerification = false
    private(set) var status = "Loading Official Website…"
    @ObservationIgnored private let websiteData = WKWebsiteDataStore.nonPersistent()
    @ObservationIgnored private var committed = false
    @ObservationIgnored private var navigationFailure: Error?
    private var generation = 0
    private let http = HTTPClient()

    func document(_ url: URL) async throws -> String {
        guard OfficialBulletinParser.allowsNavigation(url, mainFrame: true) else { throw OfficialBulletinError.invalidPage }
        let token = generation
        // After verification starts, every following page uses the same browser and cookies.
        if view == nil {
            do {
                let (data, response) = try await http.document(url)
                if response.statusCode == 200, let html = String(data: data, encoding: .utf8), !OfficialBulletinParser.isChallenge(html) { return html }
            } catch is CancellationError { throw CancellationError() }
            catch { /* Present the public browser when an HTTP read cannot proceed. */ }
        }
        try Task.checkCancellation()
        guard token == generation else { throw CancellationError() }
        let browser: WKWebView
        if let view { browser = view }
        else {
            let configuration = WKWebViewConfiguration()
            configuration.websiteDataStore = websiteData
            configuration.defaultWebpagePreferences.allowsContentJavaScript = true
            browser = WKWebView(frame: .zero, configuration: configuration)
            browser.navigationDelegate = self; browser.uiDelegate = self
            // Keep WebKit's real UA and browser APIs; no fabricated Safari/OS fingerprint.
            view = browser
        }
        needsVerification = true
        status = "Loading Official Website…"
        // Start only after the full-size sheet attaches, never in a hidden 1×1 viewport.
        let presentationDeadline = Date().addingTimeInterval(10)
        while browser.window == nil || browser.bounds.width < 100 || browser.bounds.height < 100 {
            try Task.checkCancellation()
            guard token == generation else { throw CancellationError() }
            guard Date() < presentationDeadline else { throw OfficialBulletinError.presentationUnavailable }
            try await Task.sleep(for: .milliseconds(100))
        }
        browser.stopLoading(); committed = false; navigationFailure = nil
        browser.load(URLRequest(url: url))
        let deadline = Date().addingTimeInterval(180)
        while Date() < deadline {
            try Task.checkCancellation()
            guard token == generation else { throw CancellationError() }
            if let navigationFailure { throw navigationFailure }
            // Challenges can keep subresources loading indefinitely. Inspect the committed
            // DOM without waiting for WKWebView.isLoading to become false.
            if committed, let current = browser.url, OfficialBulletinParser.allowsNavigation(current, mainFrame: true),
               let page = try? await browser.evaluateJavaScript("({html: document.documentElement.outerHTML, ready: document.readyState})") as? [String: String],
               let html = page["html"], !html.isEmpty, html.utf8.count <= 4_000_000 {
                switch OfficialBulletinParser.access(html) {
                case .blocked: throw OfficialBulletinError.blocked
                case .verification: status = "Complete the Website Verification"
                case .content:
                    if page["ready"] == "interactive" || page["ready"] == "complete" {
                        status = "Reading Bulletin Data…"
                        return html
                    }
                }
            }
            try await Task.sleep(for: .milliseconds(500))
        }
        throw URLError(.timedOut)
    }
    func finish() { view?.stopLoading(); needsVerification = false; view = nil; committed = false; navigationFailure = nil }
    func cancel() { generation += 1; finish() }
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) { committed = false }
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) { committed = true }
    private func failed(_ error: Error) {
        if (error as NSError).domain != NSURLErrorDomain || (error as NSError).code != NSURLErrorCancelled { navigationFailure = error }
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { failed(error) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { failed(error) }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { navigationFailure = URLError(.networkConnectionLost) }
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = action.request.url else { return .cancel }
        return OfficialBulletinParser.allowsNavigation(url, mainFrame: action.targetFrame?.isMainFrame != false) ? .allow : .cancel
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if action.targetFrame == nil, let url = action.request.url, OfficialBulletinParser.allowsNavigation(url, mainFrame: true) { webView.load(action.request) }
        return nil
    }
}
