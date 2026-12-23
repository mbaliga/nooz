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
    public let sourceId: String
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

/// The front page, as the core sets it.
public struct TopicSection: Decodable, Hashable, Identifiable, Sendable { public let topic: String; public let total: Int; public let stories: [Story]; public var id: String { topic } }
public struct FrontPage: Decodable, Hashable, Sendable {
    public let lead: Story
    public let seconds: [Story]
    public let sections: [TopicSection]
    public let columns: [[TopicSection]]
    public let shown: Int
    public let total: Int
    /// In the order they are read.
    public var stories: [Story] { [lead] + seconds + sections.flatMap(\.stories) }
}

/// A charged word in an article: which paragraph, and where in it, in UTF-16 as JavaScript and NSString count.
public struct Mark: Codable, Hashable, Identifiable, Sendable {
    public let paragraph: Int
    public let start: Int
    public let end: Int
    public let text: String
    public let term: String
    public let category: String
    public var id: String { "\(paragraph):\(start)" }
}
public struct TermList: Decodable, Hashable, Identifiable, Sendable { public let key: String; public let terms: [String]; public var id: String { key } }
public struct Sentence: Decodable, Hashable, Sendable { public let start: Int; public let end: Int; public let text: String }
public struct Verdict: Decodable, Sendable { public let accepted: Bool }

/// The Loom's drawing, in a space 420 wide and 880 high.
public struct Station: Codable, Hashable, Sendable { public let y: Double; public let x: Double; public let w: Double }
public struct Band: Codable, Hashable, Identifiable, Sendable { public let topic: String; public let flowed: Int; public let read: Int; public let stations: [Station]; public var id: String { topic } }
public struct Woven: Codable, Hashable, Sendable { public let bands: [Band]; public let flowed: Int; public let read: Int }
public struct Share: Decodable, Hashable, Identifiable, Sendable { public let topic: String; public let flowed: Int; public let read: Int; public let flowedShare: Int; public let readShare: Int; public var id: String { topic } }
public struct Contrast: Decodable, Hashable, Sendable { public let flowed: Int; public let read: Int; public let most: Int; public let rows: [Share]; public let widest: Share? }
public struct RegionRead: Decodable, Hashable, Identifiable, Sendable { public let region: String; public let read: Int; public var id: String { region } }
public struct Loom: Decodable, Hashable, Sendable {
    public let from: Double
    public let until: Double
    public let woven: Woven
    public let contrast: Contrast
    public let regions: [RegionRead]
    public let sources: Int
    public let delivered: Int
    public let earlier: Bool
    public let later: Bool
    public let spoken: String
}

public struct HistoryEvent: Decodable, Hashable, Sendable { public let year: Int; public let text: String; public let url: String }
public struct HistoryAnswer: Decodable, Sendable { public let events: [HistoryEvent]?; public let error: String? }
public struct Credit: Decodable, Sendable { public let credit: String; public let page: String }

public struct DictionaryState: Decodable, Equatable, Sendable { public let id: String; public let name: String; public let megabytes: Int }
public struct Sense: Decodable, Hashable, Sendable { public let number: Int; public let text: String; public let group: Bool; public let synonyms: Bool }
public struct Meaning: Decodable, Hashable, Sendable { public let word: String; public let senses: [Sense] }
