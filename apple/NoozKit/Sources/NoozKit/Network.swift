import Foundation

/// What came back from an address. Status 0 is nothing at all.
public struct Reply: Sendable {
    public var status: Int
    public var body: String
    public var url: String
    public init(status: Int, body: String, url: String) { self.status = status; self.body = body; self.url = url }
}

/// How the engine asks for a page. The app uses `Web`; the tests use one of their own.
public protocol Network: Sendable {
    func get(_ url: String, feed: Bool, timeout: TimeInterval, limit: Int) async -> Reply
}

/// The system's own networking, with no cookies and nothing kept.
public final class Web: Network {
    private let session: URLSession

    public init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCache = nil
        session = URLSession(configuration: configuration)
    }

    public func get(_ url: String, feed: Bool, timeout: TimeInterval, limit: Int) async -> Reply {
        let nothing = Reply(status: 0, body: "", url: url)
        guard let address = URL(string: url) else { return nothing }
        var request = URLRequest(url: address, timeoutInterval: timeout)
        request.setValue(feed ? "application/rss+xml, application/atom+xml, application/feed+json, application/xml;q=0.9, text/html;q=0.8, */*;q=0.5"
                              : "text/html, application/xhtml+xml, */*;q=0.5", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await session.data(for: request), let http = response as? HTTPURLResponse, data.count <= limit else { return nothing }
        return Reply(status: http.statusCode, body: Self.text(data, named: http.textEncodingName), url: http.url?.absoluteString ?? url)
    }

    /// The text in the encoding the server names, else the one the document names, else UTF-8.
    static func text(_ data: Data, named: String?) -> String {
        let head = String(decoding: data.prefix(1024), as: UTF8.self)
        let declared = head.range(of: #"(encoding|charset)\s*=\s*["']?[A-Za-z0-9_-]+"#, options: .regularExpression)
            .map { String(head[$0]).components(separatedBy: CharacterSet(charactersIn: "=\"' ")).last ?? "" }
        for name in [named, declared] {
            guard let name, !name.isEmpty else { continue }
            let encoding = CFStringConvertIANACharSetNameToEncoding(name as CFString)
            guard encoding != kCFStringEncodingInvalidId else { continue }
            if let text = String(data: data, encoding: String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(encoding))) { return text }
        }
        return String(decoding: data, as: UTF8.self)
    }
}
