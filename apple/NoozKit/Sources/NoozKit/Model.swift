import Foundation

public struct Landed: Decodable, Sendable { public let landed: Int; public let total: Int }

public struct Source: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let url: String
    public let title: String
    public let region: String
    public var lastError: String?
    public var quick: Bool?
    public var asArgument: [String: Any] { ["id": id, "url": url, "title": title, "region": region] }
}

public struct Story: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let link: String
    public let author: String
    public let publishedAt: Double
    public let summary: String
    public let image: String
    public let topic: String
    public let sourceTitle: String
    public var read: Bool
    public let saved: Bool
    public var date: Date { Date(timeIntervalSince1970: publishedAt / 1000) }
    /// What the core needs to find or fetch its text.
    public var asArgument: [String: Any] { ["id": id, "link": link] }
}

public struct Flow: Decodable, Hashable, Identifiable, Sendable {
    public let topic: String
    public let flowed: Int
    public let opened: Int
    public var id: String { topic }
}

public struct FetchResult: Decodable, Equatable, Sendable { public let added: Int; public let tried: Int; public let failed: Int }

public struct Choice: Decodable, Hashable, Identifiable, Sendable { public let url: String; public let title: String; public var id: String { url } }
public struct AddResult: Decodable, Sendable { public let added: String?; public let choices: [Choice]?; public let error: String? }

public struct Language: Decodable, Hashable, Identifiable, Sendable { public let tag: String; public let endonym: String; public let dir: String; public var id: String { tag } }
