import XCTest
@testable import NoozKit

/// Answers from a list, and remembers what was asked.
final class Pages: Network, @unchecked Sendable {
    private let lock = NSLock()
    private var pages: [String: String]
    private var log: [String] = []
    init(_ pages: [String: String]) { self.pages = pages }
    var asked: [String] { lock.withLock { log } }
    func set(_ url: String, _ body: String?) { lock.withLock { pages[url] = body } }
    func get(_ url: String, feed: Bool, timeout: TimeInterval, limit: Int) async -> Reply {
        let body: String? = lock.withLock { log.append(url); return pages[url] }
        return Reply(status: body == nil ? 0 : 200, body: body ?? "", url: url)
    }
}

final class EngineTests: XCTestCase {
    private let feed = "https://one.example/feed"
    private func rss(_ titles: [String]) -> String {
        "<rss><channel><title>One &amp; Only</title>" + titles.enumerated().map { "<item><title>\($1)</title><link>https://one.example/\($0)</link><description>Dek \($0)</description></item>" }.joined() + "</channel></rss>"
    }
    private var article: String {
        "<html><body><nav>x</nav><article>" + (1...6).map { "<p>Paragraph \($0) about the harbour, long enough to count as a paragraph of an article on its own.</p>" }.joined() + "</article></body></html>"
    }

    func testAddReadSaveSearchAndComeBack() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".sqlite").path
        let pages = Pages([feed: rss(["Harbour reopens", "Parliament votes"]), "https://one.example/0": article])
        var engine: Engine? = try Engine(path: file, network: pages)

        let added: AddResult = try await engine!.errand("addByUrl", ["one.example/feed"])
        XCTAssertEqual(added.added, "One & Only")
        var stories: [Story] = try await engine!.call("stories", [String: Any]())
        XCTAssertEqual(Set(stories.map(\.title)), ["Harbour reopens", "Parliament votes"])
        XCTAssertEqual(stories.first { $0.title == "Parliament votes" }?.topic, "politics")

        let harbour = try XCTUnwrap(stories.first { $0.title == "Harbour reopens" })
        let text: [String] = try await engine!.errand("article", [harbour.asArgument])
        XCTAssertEqual(text.count, 6)
        try await engine!.tell("markRead", harbour.id)
        try await engine!.tell("setSaved", harbour.id, true)
        try await engine!.tell("set", "offline", true)
        engine = nil

        let again = try Engine(path: file, network: pages)
        let before = pages.asked.count
        let saved: [Story] = try await again.call("saved")
        XCTAssertEqual(saved.map(\.id), [harbour.id])
        let kept: [String] = try await again.errand("article", [saved[0].asArgument])
        XCTAssertEqual(kept, text)
        stories = try await again.call("stories", ["query": "paragraph harbour"])
        XCTAssertEqual(stories.map(\.id), [harbour.id])
        XCTAssertTrue(stories[0].read)
        let result: FetchResult = try await again.errand("refresh")
        XCTAssertEqual(result, FetchResult(added: 0, tried: 1, failed: 1))
        XCTAssertEqual(pages.asked.count, before, "Offline asks for nothing")
    }

    func testWhatGoesWrongIsSaidByName() async throws {
        let engine = try Engine(path: ":memory:", network: Pages(["https://page.example": "<p>no feed</p>"]))
        for (typed, key) in [("two words", "net_not_an_address"), ("192.168.1.1/feed", "net_internal"), ("gone.example", "net_unreachable"), ("page.example", "net_no_feed_there")] {
            let r: AddResult = try await engine.errand("addByUrl", [typed])
            XCTAssertEqual(r.error, key, typed)
            let words: [String: String] = try await engine.call("words", "en")
            XCTAssertNotNil(words[key])
        }
    }

    func testRefreshReportsEachSourceAsItLands() async throws {
        let engine = try Engine(path: ":memory:", network: Pages([feed: rss(["A"])]))
        let starters: [Source] = try await engine.call("starters")
        XCTAssertEqual(starters.filter { $0.quick == true }.count, 5)
        let _: Int = try await engine.call("addSources", starters.filter { $0.quick == true }.map(\.asArgument))
        let landed = expectation(description: "progress")
        landed.expectedFulfillmentCount = 5
        let r: FetchResult = try await engine.errand("refresh", progress: { _ in landed.fulfill() })
        XCTAssertEqual(r.failed, 5)
        await fulfillment(of: [landed], timeout: 5)
        let sources: [Source] = try await engine.call("sources")
        XCTAssertEqual(sources.first?.lastError, "net_unreachable")
    }

    func testOpmlSettingsAndLanguages() async throws {
        let engine = try Engine(path: ":memory:", network: Pages([:]))
        let n: Int = try await engine.call("importOpml", "<opml><body><outline xmlUrl=\"https://a.example/f\" text=\"A\"/></body></opml>")
        XCTAssertEqual(n, 1)
        let out: String = try await engine.call("exportOpml")
        XCTAssertTrue(out.contains("https://a.example/f"))
        try await engine.tell("set", "textScale", 1.3)
        let scale: Double = try await engine.call("setting", "textScale", 1.0)
        XCTAssertEqual(scale, 1.3)
        let tag: String = try await engine.call("match", "hi-IN")
        XCTAssertEqual(tag, "hi")
        let hindi: [String: String] = try await engine.call("words", "hi")
        XCTAssertNotEqual(hindi["onboarding_done"], "Done")
    }

    func testTextInTheEncodingItCameIn() {
        let polish = "Zażółć".data(using: .isoLatin2)!
        XCTAssertEqual(Web.text(polish, named: "iso-8859-2"), "Zażółć")
        XCTAssertEqual(Web.text(Data("<?xml version=\"1.0\" encoding=\"iso-8859-2\"?>".utf8) + polish, named: nil).suffix(6), "Zażółć")
        XCTAssertEqual(Web.text(Data("Zażółć".utf8), named: nil), "Zażółć")
    }
}
