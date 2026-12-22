#if DEBUG
import NoozKit
import Foundation

/// Two feeds and their pages, for the interface tests. Not in a release build.
struct Fixtures: Network {
    func get(_ url: String, feed: Bool, timeout: TimeInterval, limit: Int) async -> Reply {
        let titles = ["Harbour reopens after the storm", "Parliament votes on the budget", "Cricket: the final goes to the last over"]
        switch url {
        case "https://one.example/feed":
            let items = titles.enumerated().map { "<item><title>\($1)</title><link>https://one.example/\($0)</link><description>The start of the story, as its feed gives it.</description></item>" }
            return Reply(status: 200, body: "<rss><channel><title>The One Example</title>\(items.joined())</channel></rss>", url: url)
        case "https://one.example/0", "https://one.example/1", "https://one.example/2":
            let text = (1...8).map { "<p>Paragraph \($0) of the whole story, which came from its own page and is long enough to read as one.</p>" }
            return Reply(status: 200, body: "<html><body><article>\(text.joined())</article></body></html>", url: url)
        default:
            return Reply(status: 0, body: "", url: url)
        }
    }
}
#endif
