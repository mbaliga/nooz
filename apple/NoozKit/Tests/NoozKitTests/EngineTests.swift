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
    func get(_ ask: Ask) async -> Reply {
        let body: String? = lock.withLock { log.append(ask.url); return pages[ask.url] }
        return Reply(status: body == nil ? 0 : 200, body: body ?? "", url: ask.url)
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

    func testTheFrontPageTheLensAndTheLoom() async throws {
        let engine = try Engine(path: ":memory:", network: Pages([feed: rss(["Harbour reopens", "Parliament votes", "Cricket final"]),
            "https://one.example/1": article.replacingOccurrences(of: "Paragraph 2", with: "The mayor’s critics slammed the so-called plan. Paragraph 2")]))
        let nothing: FrontPage? = try await engine.call("front", true, 3, 1)
        XCTAssertNil(nothing)
        let _: AddResult = try await engine.errand("addByUrl", ["one.example/feed"])
        let page: FrontPage = try await engine.call("front", true, 1, 2)
        XCTAssertEqual(page.stories.count, 3)
        XCTAssertEqual(page.columns.flatMap { $0 }.map(\.topic), page.sections.map(\.topic))

        let stories: [Story] = try await engine.call("stories", ["topic": "politics"])
        let text: [String] = try await engine.errand("article", [stories[0].asArgument])
        var marks: [Mark] = try await engine.call("marks", text)
        XCTAssertEqual(marks.map(\.text), ["slammed", "so-called"])
        XCTAssertEqual((text[1] as NSString).substring(with: NSRange(location: marks[0].start, length: marks[0].end - marks[0].start)), "slammed", "places are UTF-16, on both sides")
        let sentence: Sentence = try await engine.call("sentence", text[1], marks[0].start, marks[0].end)
        XCTAssertEqual(sentence.text, "The mayor’s critics slammed the so-called plan.")
        let good: Verdict = try await engine.call("checkRewrite", sentence.text, "The mayor’s critics opposed the so-called plan.")
        let bad: Verdict = try await engine.call("checkRewrite", sentence.text, "The mayor’s critics never opposed the 3 plans.")
        XCTAssertTrue(good.accepted)
        XCTAssertFalse(bad.accepted)
        try await engine.tell("silence", "slammed", true)
        try await engine.tell("addTerm", " plan ")
        marks = try await engine.call("marks", text)
        XCTAssertEqual(marks.map(\.category), ["editorializing_hedge", "custom"])

        try await engine.tell("markRead", stories[0].id)
        let loom: Loom = try await engine.call("loom", 1, 0, "flowed", "en")
        XCTAssertEqual([loom.woven.flowed, loom.woven.read, loom.contrast.rows.count, loom.sources], [3, 1, loom.woven.bands.count, 1])
        XCTAssertTrue(loom.spoken.contains("3 stories flowed"), loom.spoken)
        let plain = try JSONSerialization.jsonObject(with: JSONEncoder().encode(loom.woven))
        let topic: String = try await engine.call("topicAt", plain, 210, 879)
        XCTAssertEqual(topic, "politics")
    }

    func testTheDictionaryAndTodayInHistory() async throws {
        let words = "https://raw.githubusercontent.com/matthewreagan/WebstersEnglishDictionary/master/dictionary.json"
        var entries = Dictionary(uniqueKeysWithValues: (0..<2300).map { ("word\($0)", "meaning \($0)") })
        entries["quibble"] = "1. A shift or \"turn\". 2. A pun. Syn. -- Quirk."
        let pages = Pages([words: String(decoding: try JSONEncoder().encode(entries), as: UTF8.self)])
        let engine = try Engine(path: ":memory:", network: pages)
        let nothing: Meaning? = try await engine.call("define", "quibbles")
        XCTAssertNil(nothing)
        let problem: String = try await engine.errand("getDictionary")
        XCTAssertEqual(problem, "")
        let state: DictionaryState = try await engine.call("dictionary")
        XCTAssertEqual(state.id, "websters-1913")
        let found: Meaning? = try await engine.call("define", "quibbles")
        XCTAssertEqual(found?.word, "quibble")
        XCTAssertEqual(found?.senses.map(\.number), [1, 2, 0])
        XCTAssertEqual(pages.asked, [words])

        let failed: HistoryAnswer = try await engine.errand("history")
        XCTAssertEqual(failed.error, "net_unreachable")
        let today = Calendar.current.dateComponents([.month, .day], from: Date())
        let address = String(format: "https://api.wikimedia.org/feed/v1/wikipedia/en/onthisday/selected/%02d/%02d", today.month!, today.day!)
        XCTAssertEqual(pages.asked.last, address)
        pages.set(address, #"{"selected":[{"year":1947,"text":"The transistor (pictured) worked.","pages":[]}]}"#)
        let answer: HistoryAnswer = try await engine.errand("history")
        XCTAssertEqual(answer.events, [HistoryEvent(year: 1947, text: "The transistor worked.", url: "")])
    }

    func testTextInTheEncodingItCameIn() {
        let polish = "Zażółć".data(using: .isoLatin2)!
        XCTAssertEqual(Web.text(polish, named: "iso-8859-2"), "Zażółć")
        XCTAssertEqual(Web.text(Data("<?xml version=\"1.0\" encoding=\"iso-8859-2\"?>".utf8) + polish, named: nil).suffix(6), "Zażółć")
        XCTAssertEqual(Web.text(Data("Zażółć".utf8), named: nil), "Zażółć")
    }
}
