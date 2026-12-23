#if DEBUG
import Foundation
import NoozKit
import SwiftUI

/// A day's news from two papers that do not exist, and what else the app may ask for, for the
/// interface tests. Not in a release build.
struct Fixtures: Network {
    static let on = ProcessInfo.processInfo.arguments.contains("-fixtures")
    /// What Apple's model might say of a word, and one that loses a fact and must not be shown. Any other word goes to the model.
    static let rewrites = ["slammed": "criticised", "critics say": "40 critics say"]

    private static let stories: [(title: String, summary: String, hours: Double)] = [
        ("Harbour reopens after the longest storm in a decade", "Ferries sailed at dawn with fishing boats behind them. The port expects the backlog to clear by Friday.", 0.1),
        ("Parliament votes on the budget", "The minister spoke for an hour before the vote. Two states have said they will challenge it.", 0.2),
        ("Telescope finds a ring where none was expected", "The object is too small to hold one, on every model in use.", 0.3),
        ("Rail strike called off hours before it was due to start", "Unions accepted a pay offer that runs to the end of next year.", 0.4),
        ("Cricket: the final goes to the last over", "Six were needed from two balls.", 0.5),
        ("Central bank holds interest rates and changes its language", "", 0.6),
        ("Vaccine trial reports a second year of protection", "", 0.7),
        ("Glacier survey finished with drones after the bridge washed out", "", 0.8),
        ("Museum lends its paintings to bus drivers", "", 0.9),
        ("Opposition leaders meet before the election", "", 1),
        ("Chip maker opens its software tools to universities", "", 1.1),
        ("Marathon route moved away from the old town", "", 1.2),
        ("Court asks for the election rolls in full", "", 1.3),
        ("Night trains return to the coast line", "", 1.4),
    ]

    func get(_ ask: Ask) async -> Reply {
        func reply(_ body: String) -> Reply { Reply(status: 200, body: body, url: ask.url) }
        if ask.url == "https://one.example/feed" {
            let dates = DateFormatter()
            dates.locale = Locale(identifier: "en_US_POSIX")
            dates.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"
            let items = Self.stories.enumerated().map { i, s in
                let picture = i == 0 ? "<enclosure type=\"image/jpeg\" url=\"https://one.example/harbour.jpg\"/>" : ""
                return "<item><title>\(s.title)</title><link>https://one.example/\(i)</link><description>\(s.summary)</description><pubDate>\(dates.string(from: Date(timeIntervalSinceNow: -s.hours * 600)))</pubDate>\(picture)</item>"
            }
            return reply("<rss><channel><title>The One Example</title>\(items.joined())</channel></rss>")
        }
        if ask.url.hasPrefix("https://one.example/") {
            let first = "<p>Paragraph 1 of the whole story: the minister slammed the so-called reform on Monday, and critics say that the plan was utterly rushed.</p>"
            let rest = (2...8).map { "<p>Paragraph \($0) of the whole story, which came from its own page and is long enough to read as one.</p>" }
            return reply("<html><body><article>\(first)\(rest.joined())</article></body></html>")
        }
        if ask.url.contains("onthisday") {
            return reply(#"{"selected":[{"year":1972,"text":"Sixteen survivors of an air crash in the Andes were found after 72 days.","pages":[]},{"year":1947,"text":"The transistor was first demonstrated at Bell Laboratories.","pages":[]},{"year":1783,"text":"George Washington resigned as commander-in-chief of the Continental Army.","pages":[]}]}"#)
        }
        if ask.url.hasSuffix("dictionary.json") { return reply(#"{"minister": "1. A servant; a subordinate. 2. One to whom the sovereign or executive head of a government intrusts the management of affairs of state. Syn. -- Delegate; official."}"#) }
        return Reply(status: 0, body: "", url: ask.url)
    }
}

/// What stands for a photograph, since the tests ask no site for one.
struct FixturePicture: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(rgb: 0xCFD8DC)))
            context.fill(Path(CGRect(x: 0, y: size.height * 0.6, width: size.width, height: size.height)), with: .color(Color(rgb: 0x6D8792)))
            context.fill(Path(ellipseIn: CGRect(x: size.width * 0.68, y: size.height * 0.2, width: size.height * 0.2, height: size.height * 0.2)), with: .color(Color(rgb: 0xF4E3C1)))
            var hull = Path()
            hull.addLines([CGPoint(x: size.width * 0.25, y: size.height * 0.78), CGPoint(x: size.width * 0.55, y: size.height * 0.78), CGPoint(x: size.width * 0.5, y: size.height * 0.88), CGPoint(x: size.width * 0.3, y: size.height * 0.88)])
            context.fill(hull, with: .color(Color(rgb: 0x37474F)))
            var sail = Path()
            sail.addLines([CGPoint(x: size.width * 0.4, y: size.height * 0.38), CGPoint(x: size.width * 0.4, y: size.height * 0.75), CGPoint(x: size.width * 0.26, y: size.height * 0.75)])
            context.fill(sail, with: .color(Color(rgb: 0xECEFF1)))
        }
    }
}

/// The widgets at the sizes an iPhone gives them, since a test cannot reach the home screen.
struct FixtureWidgets: View {
    @EnvironmentObject private var model: Model
    var body: some View {
        ScrollView {
            if let glance = model.glance {
                VStack(spacing: 20) {
                    HStack(spacing: 20) { framed(HeadlinesGlance(glance: glance, rows: 1), 158, 158); framed(LoomGlance(glance: glance, current: true), 158, 158) }
                    framed(HeadlinesGlance(glance: glance, rows: 3), 338, 158)
                    framed(LoomGlance(glance: glance, current: false), 338, 158)
                    framed(HeadlinesGlance(glance: glance, rows: 5), 338, 354)
                }
                .padding(.vertical, 60)
            }
        }
        .frame(maxWidth: .infinity).background(Color.gray.opacity(0.4))
        .task { await model.add(address: "one.example/feed"); await model.refresh() }
    }
    private func framed(_ view: some View, _ width: Double, _ height: Double) -> some View {
        view.padding(16).frame(width: width, height: height).background(model.field).clipShape(RoundedRectangle(cornerRadius: 22))
    }
}
#endif
