import Foundation
import WebKit

/// One row from a Moxfield user's deck table, before it becomes a Deck.
struct ImportedDeck: Identifiable, Equatable {
    let id: String          // Moxfield deck id
    let name: String
    let format: String      // Moxfield's label, e.g. "Commander", "Pauper EDH"
    let colorCodes: String  // WUBRG order; empty = colorless
    let bracket: Int?       // nil when the owner did not set one

    var colors: [ManaColor] {
        ManaColor.allCases.filter { colorCodes.contains($0.rawValue) }
    }
}

/// Reads the deck table from a saved or loaded moxfield.com/users/<name> page.
enum MoxfieldParser {
    /// Returns every deck row, in page order. Filtering by format happens in the view.
    static func parse(html: String) -> [ImportedDeck] {
        let ns = html as NSString
        let rowStart = try! NSRegularExpression(pattern: #"<tr data-testid="user-profile-decks-table-row-([\w-]+)""#)
        let matches = rowStart.matches(in: html, range: NSRange(location: 0, length: ns.length))
        var decks: [ImportedDeck] = []
        for (i, m) in matches.enumerated() {
            let start = m.range.location
            let end = i + 1 < matches.count ? matches[i + 1].range.location : ns.length
            let row = ns.substring(with: NSRange(location: start, length: end - start))
            let id = ns.substring(with: m.range(at: 1))
            if let deck = parseRow(row, id: id) { decks.append(deck) }
        }
        return decks
    }

    private static func parseRow(_ row: String, id: String) -> ImportedDeck? {
        guard let rawName = firstCapture(#"href="https://moxfield\.com/decks/[\w-]+"[^>]*>([^<]*)</a>"#, in: row),
              !rawName.isEmpty else { return nil }
        let rawFormat = firstCapture(#"</a><div class="text-muted small d-xxl-none">([^<]*)"#, in: row) ?? ""
        let found = Set(captures(#"class="mana mana-([wubrgc])\b"#, in: row))
        let codes = ManaColor.allCases
            .filter { found.contains($0.rawValue.lowercased()) }
            .map(\.rawValue).joined()
        let bracket = firstCapture(#"<span class="d-lg-none" aria-hidden="true">B</span><span class="">(\d)</span>"#,
                                   in: row).flatMap(Int.init)
        return ImportedDeck(id: id, name: decode(rawName),
                            format: decode(rawFormat).trimmingCharacters(in: .whitespaces),
                            colorCodes: codes, bracket: bracket)
    }

    private static func firstCapture(_ pattern: String, in s: String) -> String? {
        let re = try! NSRegularExpression(pattern: pattern)
        let ns = s as NSString
        guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)),
              m.numberOfRanges > 1 else { return nil }
        return ns.substring(with: m.range(at: 1))
    }

    private static func captures(_ pattern: String, in s: String) -> [String] {
        let re = try! NSRegularExpression(pattern: pattern)
        let ns = s as NSString
        return re.matches(in: s, range: NSRange(location: 0, length: ns.length)).map {
            ns.substring(with: $0.range(at: 1))
        }
    }

    private static func decode(_ s: String) -> String {
        s.replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&#x27;", with: "'")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&amp;", with: "&")
    }
}

enum MoxfieldImportError: LocalizedError {
    case invalidUsername
    case rateLimited(Int)
    case http(Int)
    case noDecks
    case loadFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidUsername: "Usernames can only contain letters, numbers, - and _."
        case .rateLimited(let s): "Please wait \(s) seconds before loading another Moxfield page."
        case .http(let code): "Moxfield answered with HTTP \(code), so its page can't be loaded right now. Try the saved-page import instead."
        case .noDecks: "No decks were found on that page. Check the username, or use the saved-page import."
        case .loadFailed(let why): "The Moxfield page didn't load: \(why)"
        }
    }
}

/// Entry point for the import. Makes at most one page load per call, rate-limited,
/// and reuses a recent result for the same user without any network request.
@MainActor
enum MoxfieldImporter {
    /// The only deck formats offered for import. Matched exactly against Moxfield's label.
    static let allowedFormats: Set<String> = ["Commander"]
    /// Used for decks whose owner did not set a bracket.
    static let defaultBracket = 1
    static let minimumGap: TimeInterval = 30
    static let cacheLifetime: TimeInterval = 15 * 60

    private static var lastRequest: Date?
    private static var cache: [String: (date: Date, decks: [ImportedDeck])] = [:]

    struct FetchResult {
        let decks: [ImportedDeck]
        let fromCache: Bool
    }

    static func fetch(username raw: String) async throws -> FetchResult {
        let username = raw.trimmingCharacters(in: .whitespaces)
        guard username.range(of: #"^[A-Za-z0-9_-]+$"#, options: .regularExpression) != nil else {
            throw MoxfieldImportError.invalidUsername
        }
        let key = username.lowercased()
        if let hit = cache[key], Date().timeIntervalSince(hit.date) < cacheLifetime {
            return FetchResult(decks: hit.decks, fromCache: true)
        }
        if let last = lastRequest {
            let wait = minimumGap - Date().timeIntervalSince(last)
            if wait > 0 { throw MoxfieldImportError.rateLimited(Int(wait.rounded(.up))) }
        }
        lastRequest = Date()
        let html = try await MoxfieldPageLoader().loadHTML(username: username)
        let decks = MoxfieldParser.parse(html: html)
        guard !decks.isEmpty else { throw MoxfieldImportError.noDecks }
        cache[key] = (Date(), decks)
        return FetchResult(decks: decks, fromCache: false)
    }
}

/// Loads one user page in a WKWebView so the deck table is rendered, then returns its HTML.
/// Only the user page is requested; any other navigation is cancelled.
@MainActor
final class MoxfieldPageLoader: NSObject, WKNavigationDelegate {
    private let webView: WKWebView
    private var continuation: CheckedContinuation<String, Error>?
    private var failure: Error?
    private var pollTask: Task<Void, Never>?

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.applicationNameForUserAgent = "CommanderLog/1.0"
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        webView.navigationDelegate = self
    }

    func loadHTML(username: String) async throws -> String {
        let url = URL(string: "https://moxfield.com/users/\(username)")!
        // Overall time limit, so a stalled load can't hang the sheet.
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 40_000_000_000)
            self?.finish(.failure(MoxfieldImportError.loadFailed("timed out")))
        }
        return try await withCheckedThrowingContinuation { cont in
            continuation = cont
            webView.load(URLRequest(url: url, timeoutInterval: 20))
        }
    }

    private func finish(_ result: Result<String, Error>) {
        pollTask?.cancel()
        pollTask = nil
        guard let cont = continuation else { return }
        continuation = nil
        webView.stopLoading()
        switch result {
        case .success(let html): cont.resume(returning: html)
        case .failure(let error): cont.resume(throwing: error)
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let host = navigationAction.request.url?.host ?? ""
        decisionHandler(host == "moxfield.com" || host == "www.moxfield.com" ? .allow : .cancel)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if navigationResponse.isForMainFrame,
           let http = navigationResponse.response as? HTTPURLResponse, http.statusCode != 200 {
            failure = MoxfieldImportError.http(http.statusCode)
            decisionHandler(.cancel)
        } else {
            decisionHandler(.allow)
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // Wait for the deck rows to render, checking locally in the page (no extra requests).
        pollTask = Task { @MainActor in
            let deadline = Date().addingTimeInterval(15)
            while Date() < deadline {
                if Task.isCancelled { return }
                let any = try? await webView.evaluateJavaScript(
                    "document.querySelectorAll('[data-testid^=\"user-profile-decks-table-row-\"]').length")
                if (any as? Int ?? 0) > 0 { break }
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
            let html = try? await webView.evaluateJavaScript("document.documentElement.outerHTML")
            self.finish(.success(html as? String ?? ""))
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        finish(.failure(failure ?? MoxfieldImportError.loadFailed(error.localizedDescription)))
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        finish(.failure(failure ?? MoxfieldImportError.loadFailed(error.localizedDescription)))
    }
}
