import Foundation

struct PortalSnapshot: Decodable, Sendable {
    var origin: String
    var path: String
    var blocked: Bool
    var signedIn: Bool
    var portalHref: String?
    var casesHref: String?
    var receipts: Int
}
enum PortalAction: Equatable { case waitForSignIn, waitForCases, navigate(URL), synchronize }
enum PortalFlow {
    static let signIn = URL(string: "https://myaccount.uscis.gov/sign-in")!
    static let portal = URL(string: "https://my.uscis.gov/account/applicant")!
    // Reopening/retrying a browser must not reset a pending password/MFA form.
    static func recoveryURL(current: URL?, isLoading: Bool, verification: Bool) -> URL? {
        guard !isLoading else { return nil }
        if let current, allowed(current.absoluteString) != nil {
            if isAuthenticationPath(current.path) || current.host == "myaccount.uscis.gov" { return nil }
            if verification { return current }
        }
        return portal
    }
    static func isAuthenticationPath(_ rawPath: String) -> Bool {
        let path = (rawPath.removingPercentEncoding ?? rawPath).lowercased()
        let segments = path.split(separator: "/")
        return segments.contains(where: { ["auth", "mfa", "authentication", "two-factor", "otp"].contains(String($0)) }) ||
            ["sign-in", "sign_in", "login", "two_factor", "verify", "challenge", "password"].contains(where: path.contains)
    }
    static func canAdvance(from url: URL?, matching page: PortalSnapshot? = nil) -> Bool {
        guard let url, allowed(url.absoluteString) != nil else { return false }
        guard !isAuthenticationPath(url.path) else { return false }
        if let page { return url.scheme! + "://" + url.host! == page.origin && url.path == page.path }
        return true
    }
    static func next(_ page: PortalSnapshot) -> PortalAction {
        guard ["https://myaccount.uscis.gov", "https://my.uscis.gov"].contains(page.origin) else { return .waitForSignIn }
        guard !page.blocked, !isAuthenticationPath(page.path) else { return .waitForSignIn }
        if page.origin == "https://my.uscis.gov" {
            if page.receipts > 0 { return .synchronize }
            // The post-SSO landing page may expose no case-list link at all.
            // Enter the protected applicant route; USCIS still enforces the session.
            if page.path == "/" || page.path.isEmpty { return .navigate(portal) }
            if let text = page.casesHref, let url = allowed(text), url.host == "my.uscis.gov", !isAuthenticationPath(url.path), url.path != page.path { return .navigate(url) }
            return .waitForCases
        }
        if let text = page.portalHref, let url = allowed(text) { return .navigate(url) }
        return page.signedIn ? .navigate(portal) : .waitForSignIn
    }
    static func allowed(_ text: String) -> URL? {
        guard let url = URL(string: text), url.scheme == "https", ["myaccount.uscis.gov", "my.uscis.gov"].contains(url.host ?? ""), (url.port == nil || url.port == 443), url.user == nil, url.password == nil else { return nil }
        return url
    }
}
