import Foundation
import JavaScriptCore

/// The core in native/src, on a queue of its own: ask it something and await the answer.
public final class Engine: @unchecked Sendable {
    // Everything below `queue` is touched only on it.
    private let queue = DispatchQueue(label: "nooz.engine", qos: .userInitiated)
    private let context: JSContext
    private let database: Database
    private let network: Network
    private var errands: [Int: (done: (Result<String, Error>) -> Void, progress: (String) -> Void)] = [:]
    private var tokens = 0
    private var offline = false

    /// - Parameter path: the SQLite file, or ":memory:".
    public init(path: String, network: Network = Web()) throws {
        guard let context = JSContext() else { throw EngineError("JavaScriptCore is not available") }
        self.context = context
        self.network = network
        database = try Database(path: path)
        try queue.sync { try start() }
    }

    private func start() throws {
        let database = self.database
        let sql: @convention(block) (String, String) -> String = { database.run($0, $1) }
        let get: @convention(block) (Int, String, String, String, Double, Int) -> Void = { [weak self] id, url, accept, agent, milliseconds, limit in
            self?.fetch(id, Ask(url: url, accept: accept, agent: agent, timeout: milliseconds / 1000, limit: limit))
        }
        let later: @convention(block) () -> Void = { [weak self] in
            guard let self else { return }
            self.queue.async {
                _ = self.context.objectForKeyedSubscript("carryOn")?.call(withArguments: [])
                self.context.exception = nil
            }
        }
        let done: @convention(block) (Int, String) -> Void = { [weak self] token, json in
            self?.errands.removeValue(forKey: token)?.done(.success(json))
        }
        let progress: @convention(block) (Int, String) -> Void = { [weak self] token, json in self?.errands[token]?.progress(json) }
        context.setObject(sql, forKeyedSubscript: "__sql" as NSString)
        context.setObject(get, forKeyedSubscript: "__get" as NSString)
        context.setObject(done, forKeyedSubscript: "__done" as NSString)
        context.setObject(progress, forKeyedSubscript: "__progress" as NSString)
        context.setObject(later, forKeyedSubscript: "__later" as NSString)

        for name in ["nooz", "bridge"] {
            guard let url = Bundle.module.url(forResource: name, withExtension: "js") ?? Bundle.module.url(forResource: name, withExtension: "js", subdirectory: "Resources"),
                  let code = try? String(contentsOf: url, encoding: .utf8) else { throw EngineError("\(name).js is not in the package: run apple/scripts/stage.sh") }
            context.evaluateScript(code.replacingOccurrences(of: ".pragma library", with: ""), withSourceURL: url)
            try complain()
        }
        context.evaluateScript("open()")
        try complain()
        offline = try ask("setting", ["offline", false])
    }

    private func complain() throws {
        guard let exception = context.exception else { return }
        context.exception = nil
        throw EngineError("\(exception)")
    }

    private func fetch(_ id: Int, _ ask: Ask) {
        let refused = offline
        let network = self.network
        Task {
            // Offline means that nothing is asked for, whoever asks.
            let reply = refused ? Reply(status: 0, body: "", url: ask.url) : await network.get(ask)
            self.queue.async {
                _ = self.context.objectForKeyedSubscript("answered")?.call(withArguments: [id, reply.status, reply.body, reply.url])
                self.context.exception = nil
            }
        }
    }

    /// On the queue only.
    private func ask<T: Decodable>(_ name: String, _ arguments: [Any]) throws -> T {
        let json = context.objectForKeyedSubscript("call")?.call(withArguments: [name, try Self.encode(arguments)])?.toString() ?? "null"
        try complain()
        return try Self.decode(json)
    }

    private static func encode(_ arguments: [Any]) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: arguments), as: UTF8.self)
    }
    private static func decode<T: Decodable>(_ json: String) throws -> T {
        try JSONDecoder().decode(T.self, from: Data(json.utf8))
    }

    /// Asks for something the store knows, and waits for it.
    public func call<T: Decodable>(_ name: String, _ arguments: Any...) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { continuation.resume(with: Result { try self.ask(name, arguments) }) }
        }
    }
    /// Tells the store something.
    public func tell(_ name: String, _ arguments: Any...) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async {
                continuation.resume(with: Result {
                    let _: Nothing = try self.ask(name, arguments)
                    if name == "set", arguments.first as? String == "offline" { self.offline = arguments.last as? Bool ?? false }
                })
            }
        }
    }
    /// Sends the core on something that needs the network. `progress` comes on no particular thread.
    public func errand<T: Decodable>(_ name: String, _ arguments: [Any] = [], progress: @escaping @Sendable (Landed) -> Void = { _ in }) async throws -> T {
        let json: String = try await withCheckedThrowingContinuation { continuation in
            queue.async {
                self.tokens += 1
                let token = self.tokens
                self.errands[token] = (done: { continuation.resume(with: $0) }, progress: { if let p: Landed = try? Self.decode($0) { progress(p) } })
                do {
                    _ = self.context.objectForKeyedSubscript("begin")?.call(withArguments: [name, try Self.encode(arguments), token])
                    try self.complain()
                } catch {
                    self.errands.removeValue(forKey: token)?.done(.failure(error))
                }
            }
        }
        return try Self.decode(json)
    }
}

/// An answer nobody needs, whatever it is.
struct Nothing: Decodable { init(from decoder: Decoder) throws {} }
