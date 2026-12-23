import Foundation

/// What came back from an address. Status 0 is nothing at all.
public struct Reply: Sendable {
    public var status: Int
    public var body: String
    public var url: String
    public init(status: Int, body: String, url: String) { self.status = status; self.body = body; self.url = url }
}

/// A request, as the core words it. `agent` is who is asking, where a site wants to be told.
public struct Ask: Sendable {
    public var url: String
    public var accept: String
    public var agent: String
    public var timeout: TimeInterval
    public var limit: Int
}

/// How the engine asks for a page. The app uses `Web`; the tests use one of their own.
public protocol Network: Sendable {
    func get(_ ask: Ask) async -> Reply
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

    public func get(_ ask: Ask) async -> Reply {
        let nothing = Reply(status: 0, body: "", url: ask.url)
        guard let address = URL(string: ask.url) else { return nothing }
        var request = URLRequest(url: address, timeoutInterval: ask.timeout)
        request.setValue(ask.accept, forHTTPHeaderField: "Accept")
        if !ask.agent.isEmpty { request.setValue(ask.agent, forHTTPHeaderField: "Api-User-Agent") }
        guard let (data, response) = try? await session.data(for: request), let http = response as? HTTPURLResponse, data.count <= ask.limit else { return nothing }
        return Reply(status: http.statusCode, body: Self.text(data, named: http.textEncodingName), url: http.url?.absoluteString ?? ask.url)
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
