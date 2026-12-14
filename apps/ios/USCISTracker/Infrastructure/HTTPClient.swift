import Foundation

// One public-only transport; it has no cookie storage or account credential access.
actor HTTPClient: PublicJSONTransport {
    private let session: URLSession
    init() { let c = URLSessionConfiguration.ephemeral; c.httpCookieStorage = nil; c.httpShouldSetCookies = false; c.timeoutIntervalForRequest = 25; session = URLSession(configuration: c) }
    func document(_ url: URL) async throws -> (Data, HTTPURLResponse) {
        guard ["travel.state.gov", "www.uscis.gov", "uscis.gov"].contains(url.host), url.scheme == "https" else { throw URLError(.badURL) }
        var request = URLRequest(url: url); request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse, let final = response.url, final.scheme == "https", ["travel.state.gov", "www.uscis.gov", "uscis.gov"].contains(final.host), data.count <= 4_000_000 else { throw URLError(.badServerResponse) }
        return (data, response)
    }
    func get(_ url: URL, etag: String? = nil) async throws -> (Data, HTTPURLResponse) {
        guard url.scheme == "https" else { throw URLError(.secureConnectionFailed) }
        var r = URLRequest(url: url); r.setValue("application/json", forHTTPHeaderField: "Accept"); if let etag { r.setValue(etag, forHTTPHeaderField: "If-None-Match") }
        let (d, response) = try await session.data(for: r)
        guard let h = response as? HTTPURLResponse, (200..<300).contains(h.statusCode) || h.statusCode == 304 else { throw URLError(.badServerResponse) }; return (d, h)
    }
}
