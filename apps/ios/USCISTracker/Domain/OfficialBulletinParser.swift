import Foundation

enum OfficialBulletinError: LocalizedError {
    case invalidPage, noBulletins, unsupportedTable, cancelled, blocked, presentationUnavailable
    var errorDescription: String? { switch self {
    case .invalidPage: "The official page could not be verified. Your saved dates are unchanged."
    case .noBulletins: "No published bulletin links were found on the official page."
    case .unsupportedTable: "The official bulletin table format has changed. Your saved dates are unchanged."
    case .cancelled: "Official refresh was cancelled. Your saved dates are unchanged."
    case .blocked: "The official website blocked this connection. Try again later or use Refresh in Visa Bulletin to load the public dataset. Your saved dates are unchanged."
    case .presentationUnavailable: "The verification browser could not open. Close any other sheet and try again."
    } }
}
struct OfficialBulletinLink: Equatable, Sendable { let month: String; let url: URL }
struct ParsedOfficialBulletin: Sendable {
    let month: String
    let tables: [String: [String: [String: String]]]
    let published: String?
}
enum OfficialBulletinParser {
    static let indexURL = URL(string: "https://travel.state.gov/content/travel/en/legal/visa-law0/visa-bulletin.html")!
    static let rulesURL = URL(string: "https://www.uscis.gov/visabulletininfo")!
    static let monthNames = ["january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december"]
    static func matches(_ pattern: String, _ text: String) -> [[String]] {
        guard let expression = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else { return [] }
        return expression.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match in
            (0..<match.numberOfRanges).map { Range(match.range(at: $0), in: text).map { String(text[$0]) } ?? "" }
        }
    }
    static func text(_ html: String) -> String {
        var value = html.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        for (entity, replacement) in ["&nbsp;":" ", "&#160;":" ", "&amp;":"&", "&quot;":"\"", "&#39;":"'", "&ndash;":"-", "&mdash;":"-"] { value = value.replacingOccurrences(of: entity, with: replacement) }
        return value.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    static func links(_ html: String) throws -> [OfficialBulletinLink] {
        var links: [String: URL] = [:]
        for row in matches("<a\\b[^>]*href\\s*=\\s*[\"']([^\"']+)[\"'][^>]*>", html) {
            guard let url = URL(string: row[1].replacingOccurrences(of: "&amp;", with: "&"), relativeTo: indexURL)?.absoluteURL,
                  url.scheme == "https", url.host == "travel.state.gov",
                  url.path.hasPrefix("/content/travel/en/legal/visa-law0/visa-bulletin/"),
                  let name = matches("visa-bulletin-for-([a-z]+)-(20[0-9]{2})\\.html$", url.path).first,
                  let index = monthNames.firstIndex(of: name[1].lowercased()) else { continue }
            var components = URLComponents(url: url, resolvingAgainstBaseURL: false); components?.query = nil; components?.fragment = nil
            links[name[2] + String(format: "-%02d", index + 1)] = components?.url
        }
        guard !links.isEmpty else { throw OfficialBulletinError.noBulletins }
        return links.map { OfficialBulletinLink(month: $0.key, url: $0.value) }.sorted { $0.month > $1.month }
    }
    static func parse(_ html: String, month: String) throws -> ParsedOfficialBulletin {
        guard let monthDate = CalendarDate.parse(month + "-01") else { throw OfficialBulletinError.invalidPage }
        let monthIndex = Int(month.suffix(2))! - 1
        let expected = monthNames[monthIndex] + " " + month.prefix(4)
        let headings = matches("<h1\\b[^>]*>(.*?)</h1>", html).map { text($0[1]).lowercased() }
        guard headings.contains(where: { $0.contains("visa bulletin") && $0.contains(expected) }), !isChallenge(html) else { throw OfficialBulletinError.invalidPage }
        _ = monthDate
        var tables: [String: [String: [String: String]]] = [:]
        var counts: [String: Int] = [:]
        for table in matches("<table\\b[^>]*>(.*?)</table>", html) {
            let rows = matches("<tr\\b[^>]*>(.*?)</tr>", table[1]).map { matches("<t[dh]\\b[^>]*>(.*?)</t[dh]>", $0[1]).map { text($0[1]) } }
            guard let header = rows.first, header.count >= 3 else { continue }
            let heading = header[0].lowercased()
            let kind = heading.contains("family") ? "family" : heading.contains("employment") ? "employment" : ""
            guard !kind.isEmpty else { continue }
            let occurrence = counts[kind, default: 0]
            guard occurrence < 2 else { throw OfficialBulletinError.unsupportedTable }
            counts[kind] = occurrence + 1
            let key = kind + (occurrence == 0 ? "_a" : "_b")
            let columns = header.map(country)
            guard ["ROW", "CN", "IN", "MX", "PH"].allSatisfy({ columns.contains($0) }) else { throw OfficialBulletinError.unsupportedTable }
            for cells in rows.dropFirst() {
                guard let first = cells.first, let category = category(first, kind: kind) else { continue }
                guard cells.count == header.count else { throw OfficialBulletinError.unsupportedTable }
                for i in 1..<cells.count {
                    guard let country = columns[i] else { continue }
                    guard let value = cutoff(cells[i]) else { throw OfficialBulletinError.unsupportedTable }
                    if let existing = tables[key]?[category]?[country], existing != value { throw OfficialBulletinError.unsupportedTable }
                    tables[key, default: [:]][category, default: [:]][country] = value
                }
            }
        }
        guard counts["family"] == 2, counts["employment"] == 2,
              ["family_a", "family_b"].allSatisfy({ table in ["F1", "F2A", "F2B", "F3", "F4"].allSatisfy { tables[table]?[$0]?["ROW"] != nil } }),
              ["employment_a", "employment_b"].allSatisfy({ table in ["EB1", "EB2", "EB3", "EB4", "EW", "EB5_UNRESERVED"].allSatisfy { tables[table]?[$0]?["CN"] != nil } }) else { throw OfficialBulletinError.unsupportedTable }
        return ParsedOfficialBulletin(month: month, tables: tables, published: publicationDate(html))
    }
    static func publicationDate(_ html: String) -> String? {
        let patterns = ["[\"']datePublished[\"']\\s*:\\s*[\"']([0-9]{4}-[0-9]{2}-[0-9]{2})", "<meta[^>]*(?:property|name)=[\"']article:published_time[\"'][^>]*content=[\"']([0-9]{4}-[0-9]{2}-[0-9]{2})", "<meta[^>]*content=[\"']([0-9]{4}-[0-9]{2}-[0-9]{2})[^\"']*[\"'][^>]*(?:property|name)=[\"']article:published_time[\"']"]
        for pattern in patterns { if let date = matches(pattern, html).first?[1], CalendarDate.parse(date) != nil { return date } }
        return nil
    }
    static func uscisMonthLinks(_ html: String) -> [String: URL] {
        var result: [String: URL] = [:]
        for row in matches("<a\\b[^>]*href\\s*=\\s*[\"']([^\"']+)[\"'][^>]*>(.*?)</a>", html) {
            guard let date = matches("(" + monthNames.joined(separator: "|") + ") (20[0-9]{2})", text(row[2])).first,
                  let index = monthNames.firstIndex(of: date[1].lowercased()),
                  let url = URL(string: row[1], relativeTo: rulesURL)?.absoluteURL,
                  url.scheme == "https", url.host == "www.uscis.gov" else { continue }
            result[date[2] + String(format: "-%02d", index + 1)] = url
        }
        return result
    }
    static func rules(_ html: String) -> [String: [String: String]] {
        guard !isChallenge(html) else { return [:] }
        let value = text(html)
        var result: [String: [String: String]] = [:]
        // Match an affirmative instruction, not a link label or generic explanation.
        for row in matches("For all (family-sponsored|employment-based) preference categories,? you must use the (Dates for Filing|Final Action Dates) chart[^.]{0,180}?for (January|February|March|April|May|June|July|August|September|October|November|December) (20[0-9]{2})", value) {
            guard let month = monthNames.firstIndex(of: row[3].lowercased()) else { continue }
            let key = row[4] + String(format: "-%02d", month + 1)
            result[key, default: [:]][row[1].lowercased().hasPrefix("family") ? "family" : "employment"] = row[2].lowercased().hasPrefix("dates") ? "dates_for_filing" : "final_action"
        }
        return result
    }
    static func isChallenge(_ html: String) -> Bool {
        access(html) != .content
    }
    enum Access: Equatable { case content, verification, blocked }
    static func access(_ html: String) -> Access {
        let value = text(html).lowercased()
        if ["sorry, you have been blocked", "you are unable to access", "access denied", "request rejected"].contains(where: value.contains) { return .blocked }
        if ["just a moment", "verify you are human", "verify you are a human", "verifying you are human", "checking your browser", "checking if the site connection is secure", "performing security verification", "enable javascript and cookies", "please enable cookies"].contains(where: value.contains) { return .verification }
        return .content
    }
    static func allowsNavigation(_ url: URL, mainFrame: Bool) -> Bool {
        if !mainFrame { return url.scheme == "https" || ["about:blank", "about:srcdoc"].contains(url.absoluteString) }
        return url.scheme == "https" && ["travel.state.gov", "www.uscis.gov", "uscis.gov"].contains(url.host)
    }
    private static func country(_ value: String) -> String? {
        let value = value.lowercased()
        if value.contains("all chargeability") || value.contains("allchargeability") { return "ROW" }
        if value.contains("china") { return "CN" }; if value.contains("india") { return "IN" }
        if value.contains("mexico") { return "MX" }; if value.contains("philippines") { return "PH" }
        if value.contains("vietnam") { return "VN" }; if value.contains("salvador") { return "SV_GT_HN" }; return nil
    }
    private static func category(_ raw: String, kind: String) -> String? {
        let value = raw.lowercased().replacingOccurrences(of: "[^a-z0-9]", with: "", options: .regularExpression)
        if kind == "family" { return ["f1", "f2a", "f2b", "f3", "f4"].contains(value) ? value.uppercased() : nil }
        if value.contains("otherworkers") { return "EW" }; if value.contains("religious") { return "EB4_RW" }
        if value.hasPrefix("1st") { return "EB1" }; if value.hasPrefix("2nd") { return "EB2" }; if value.hasPrefix("3rd") { return "EB3" }; if value.hasPrefix("4th") { return "EB4" }
        if value.hasPrefix("5th") {
            if value.contains("rural") { return "EB5_RURAL" }; if value.contains("highunemployment") { return "EB5_HIGH_UNEMPLOYMENT" }; if value.contains("infrastructure") { return "EB5_INFRASTRUCTURE" }; if value.contains("unreserved") { return "EB5_UNRESERVED" }
        }
        return nil
    }
    static func cutoff(_ raw: String) -> String? {
        let value = raw.uppercased().replacingOccurrences(of: "[^A-Z0-9]", with: "", options: .regularExpression)
        if value == "C" || value == "U" { return value }
        guard let parts = matches("^([0-9]{2})([A-Z]{3})([0-9]{2})$", value).first,
              let day = Int(parts[1]), let month = monthNames.firstIndex(where: { $0.prefix(3).uppercased() == parts[2] }), let shortYear = Int(parts[3]) else { return nil }
        let date = String(format: "%04d-%02d-%02d", shortYear < 50 ? 2000 + shortYear : 1900 + shortYear, month + 1, day)
        return CalendarDate.parse(date) == nil ? nil : date
    }
}
