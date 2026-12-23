import Foundation

// What the home screen needs to know, and nothing that can ask for more: the widgets link
// this and not the engine, so they have no way to the network or to the reader's data.

/// The Loom's drawing, in a space 420 wide and 880 high.
public struct Station: Codable, Hashable, Sendable { public let y: Double; public let x: Double; public let w: Double }
public struct Band: Codable, Hashable, Identifiable, Sendable { public let topic: String; public let flowed: Int; public let read: Int; public let stations: [Station]; public var id: String { topic } }
public struct Woven: Codable, Hashable, Sendable { public let bands: [Band]; public let flowed: Int; public let read: Int }

/// Written by the app after a fetch or a read, and read by the widgets.
public struct Glance: Codable, Hashable, Sendable {
    public struct Headline: Codable, Hashable, Identifiable, Sendable {
        public let id: String
        public let title: String
        public let sourceTitle: String
        public let publishedAt: Double
        public var date: Date { Date(timeIntervalSince1970: publishedAt / 1000) }
        /// What opens the story in the app.
        public var url: URL { URL(string: "nooz://story/" + (id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")) ?? Glance.home }
    }
    public let at: Double
    public let sources: Int
    public let stories: [Headline]
    public let woven: Woven
    public let ease: [[Double]]
    /// The few words the widgets use, in the reader's language.
    public var words: [String: String]?
    public var theme: String?

    public static let home = URL(string: "nooz://front")!
    public static let loom = URL(string: "nooz://loom")!
    public static let group = "group.com.asoc.nooz"

    /// The file both can see, or nil where the app was not signed for the group.
    private static var file: URL? { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent("glance.json") }
    public static func read() -> Glance? { file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Glance.self, from: $0) } }
    /// True when it was new.
    public func write() -> Bool {
        guard var file = Self.file else { return false }
        if let there = Self.read(), there.stories == stories, there.woven == woven, there.sources == sources, there.words == words, there.theme == theme, Calendar.current.isDate(there.date, inSameDayAs: date) { return false }
        guard let data = try? JSONEncoder().encode(self), (try? data.write(to: file, options: .atomic)) != nil else { return false }
        // Out of backups, like everything else that says what was read.
        var kept = URLResourceValues()
        kept.isExcludedFromBackup = true
        try? file.setResourceValues(kept)
        return true
    }
    public var date: Date { Date(timeIntervalSince1970: at / 1000) }

    public func say(_ key: String, _ numbers: Int...) -> String {
        var text = words?[key] ?? ""
        for (i, n) in numbers.enumerated() { text = text.replacingOccurrences(of: "%\(i + 1)$d", with: "\(n)") }
        return text
    }
}
