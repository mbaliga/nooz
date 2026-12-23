import NoozKit
import SwiftUI
import UIKit
import WidgetKit

/// What the screens show, and what they can ask for. The rules are in the engine.
@MainActor
final class Model: ObservableObject {
    @Published private(set) var ready = false
    @Published private(set) var failure: String?

    @Published private(set) var stories: [Story] = []
    @Published private(set) var saved: [Story] = []
    @Published private(set) var sources: [Source] = []
    @Published private(set) var starters: [Source] = []
    @Published private(set) var today: [Flow] = []
    @Published private(set) var front: FrontPage?
    /// How many columns the front page has room for, which decides what goes on it.
    @Published var frontColumns = 1 { didSet { if frontColumns != oldValue { Task { await setFront() } } } }
    @Published private(set) var topics: [String] = []
    @Published private(set) var held = 0

    @Published var query = "" { didSet { if query != oldValue { reload() } } }
    @Published var topic = "" { didSet { if topic != oldValue { reload() } } }
    @Published var unreadOnly = false { didSet { if unreadOnly != oldValue { reload() } } }

    @Published private(set) var refreshing = false
    @Published private(set) var landed = 0
    @Published private(set) var total = 0
    @Published private(set) var lastResult: FetchResult?
    /// A line that says what just happened.
    @Published var notice: String?

    @Published private(set) var theme = "system"
    @Published private(set) var font = "grotesk"
    @Published private(set) var textScale = 1.0
    @Published private(set) var images = true
    @Published private(set) var offline = false
    @Published private(set) var keepOffline = 0
    @Published private(set) var lens = false
    @Published private(set) var lensOff: Set<String> = []
    @Published private(set) var lensOwn: [String] = []
    @Published private(set) var lexicon: [TermList] = []
    @Published private(set) var dictionary: DictionaryState?
    /// Nil when no dictionary is being downloaded; else how much of it has been put away.
    @Published private(set) var wordsLanded: Double?
    @Published private(set) var showsHistory = false
    @Published private(set) var history: [HistoryEvent] = []
    @Published private(set) var historyFailed = false
    @Published private(set) var historyCredit: Credit?
    @Published private(set) var ease: [[Double]] = []
    @Published private(set) var language = ""
    @Published private(set) var languages: [Language] = []
    @Published private(set) var rightToLeft = false
    private var words: [String: String] = [:]
    private var engine: Engine?
    private var generation = 0

    func start() async {
        guard engine == nil else { return }
        do {
            // Left out of iCloud's and the computer's backups, as the Android app is out of Google's: what is read here stays here.
            var folder = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("Nooz", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var kept = URLResourceValues()
            kept.isExcludedFromBackup = true
            try folder.setResourceValues(kept)
            var engine = try Engine(path: folder.appendingPathComponent("nooz.sqlite").path)
            #if DEBUG
            // The interface tests bring their own news, so that they do not depend on anyone's site.
            if Fixtures.on {
                engine = try Engine(path: ":memory:", network: Fixtures())
                try await engine.tell("set", "todayInHistory", true)
                if ProcessInfo.processInfo.arguments.contains("-dark") { try await engine.tell("set", "theme", "dark") }
            }
            #endif
            self.engine = engine
            theme = try await engine.call("setting", "theme", "system")
            font = try await engine.call("setting", "font", "grotesk")
            textScale = try await engine.call("setting", "textScale", 1.0)
            images = try await engine.call("setting", "images", true)
            offline = try await engine.call("setting", "offline", false)
            keepOffline = try await engine.call("setting", "keepOffline", 0)
            language = try await engine.call("setting", "language", "")
            lens = try await engine.call("setting", "lens", false)
            showsHistory = try await engine.call("setting", "todayInHistory", false)
            lexicon = try await engine.call("lexicon")
            dictionary = try await engine.call("dictionary")
            historyCredit = try await engine.call("historyCredit")
            ease = try await engine.call("ease")
            languages = try await engine.call("locales")
            await loadTerms()
            starters = try await engine.call("starters")
            try await loadWords()
            await load()
            ready = true
            await refreshIfStale()
            await loadHistory()
        } catch {
            failure = "Nooz could not open its own data: \(error)"
        }
    }

    // MARK: words

    private var tag = "en"
    private func loadWords() async throws {
        guard let engine else { return }
        var tag = language
        if tag.isEmpty { tag = try await engine.call("match", Locale.preferredLanguages.first ?? "en") }
        let chosen = tag
        self.tag = chosen
        words = try await engine.call("words", chosen)
        rightToLeft = languages.contains { $0.tag == chosen && $0.dir == "rtl" }
    }

    func tr(_ key: String, _ arguments: CVarArg...) -> String {
        var text = words[key] ?? key
        for (i, argument) in arguments.enumerated() {
            for kind in ["s", "d"] { text = text.replacingOccurrences(of: "%\(i + 1)$\(kind)", with: "\(argument)") }
        }
        return text.replacingOccurrences(of: "%%", with: "%")
    }
    func topicName(_ key: String) -> String { tr("topic_" + key) }
    func regionName(_ key: String) -> String { tr("region_" + key.replacingOccurrences(of: "-", with: "_")) }

    // MARK: stories

    private func reload() { Task { await load() } }

    func load() async {
        guard let engine else { return }
        generation += 1
        let mine = generation
        do {
            var options: [String: Any] = ["query": query, "topic": topic, "unread": unreadOnly]
            if topic.isEmpty { options["topic"] = nil }
            let found: [Story] = try await engine.call("stories", options)
            let kept: [Story] = try await engine.call("saved")
            let feeds: [Source] = try await engine.call("sources")
            let day: [Flow] = try await engine.call("flow", 1)
            let all: [Flow] = try await engine.call("flow", 61)
            let order: [String] = try await engine.call("topics")
            let count: Int = try await engine.call("count")
            // Typing asks faster than the answers come; only the last one counts.
            guard mine == generation else { return }
            stories = found
            saved = kept
            sources = feeds
            today = day
            let present = Set(all.map(\.topic))
            topics = order.filter(present.contains)
            held = count
        } catch {
            notice = "\(error)"
        }
        await setFront()
    }

    /// Leaves the widgets what they show, when it has changed.
    private func leaveGlance() async {
        guard let engine, !refreshing, var glance: Glance = try? await engine.call("glance") else { return }
        glance.words = ["glance_nothing": tr("glance_nothing"), "glance_end_one": tr("glance_end_one"), "glance_end_many": tr("glance_end_many"),
                        "loom_flowed_label": tr("loom_flowed_label"), "loom_read_label": tr("loom_read_label"), "loom_today": tr("loom_today")]
        glance.theme = theme
        self.glance = glance
        // A file and a word to another process: neither is worth holding a page up for.
        let ready = glance
        Self.widgets.async { if ready.write() { WidgetCenter.shared.reloadAllTimelines() } }
    }
    private(set) var glance: Glance?
    private static let widgets = DispatchQueue(label: "nooz.widgets", qos: .utility)

    private func setFront() async {
        await leaveGlance()
        front = try? await engine?.call("front", images && !offline, [1: 3, 2: 2][frontColumns] ?? 4, frontColumns)
    }

    /// Offline, fetching, or what a fetch could not get, when there is any of that to say.
    var status: String? {
        if offline { return tr("offline_on") }
        if refreshing { return tr("list_fetching") }
        if let last = lastResult, last.failed > 0 { return tr("fetch_some_failed", last.failed, last.tried) }
        return nil
    }
    func clearFilter() { query = ""; topic = ""; unreadOnly = false }

    func refreshIfStale() async {
        guard let engine, ready else { return }
        let last: Double = (try? await engine.call("setting", "lastRefresh", 0)) ?? 0
        if Date().timeIntervalSince1970 * 1000 - last > 3_600_000 { await refresh() }
    }

    func refresh() async {
        guard let engine, !refreshing, !offline, !sources.isEmpty else { return }
        refreshing = true
        landed = 0
        total = sources.count
        do {
            let result: FetchResult = try await engine.errand("refresh", progress: { p in
                Task { @MainActor in self.landed = p.landed; self.total = p.total }
            })
            lastResult = result
            if result.failed < result.tried { try await engine.tell("set", "lastRefresh", Date().timeIntervalSince1970 * 1000) }
        } catch {
            notice = "\(error)"
        }
        refreshing = false
        await load()
        await loadHistory()
        await keepText()
    }

    private func keepText() async {
        guard let engine, keepOffline > 0, !offline else { return }
        let _: Int? = try? await engine.errand("keepForOffline", [keepOffline])
    }

    func story(_ id: String) async -> Story? { try? await engine?.call("story", id) }
    func text(of story: Story) async -> [String] {
        guard let engine else { return [] }
        return (try? await engine.errand("article", [story.asArgument])) ?? []
    }
    func minutes(_ paragraphs: [String]) async -> Int {
        guard let engine else { return 1 }
        return (try? await engine.call("minutes", paragraphs)) ?? 1
    }
    func markRead(_ story: Story) async {
        try? await engine?.tell("markRead", story.id)
        // Marked where it stands: under "Unread" the row would otherwise go while its story is open.
        for i in stories.indices where stories[i].id == story.id { stories[i].read = true }
        await setFront()
        if let engine, let day: [Flow] = try? await engine.call("flow", 1) { today = day }
    }
    func isSaved(_ story: Story) -> Bool { saved.contains { $0.id == story.id } }
    func toggleSaved(_ story: Story) async {
        try? await engine?.tell("setSaved", story.id, !isSaved(story))
        await load()
    }

    // MARK: the Loom

    func loom(span: Int, back: Int, order: String) async -> Loom? { try? await engine?.call("loom", span, back, order, tag) }
    func topic(in woven: Woven, x: Double, y: Double) async -> String {
        guard let engine, let data = try? JSONEncoder().encode(woven), let plain = try? JSONSerialization.jsonObject(with: data) else { return "" }
        return (try? await engine.call("topicAt", plain, x, y)) ?? ""
    }

    // MARK: the lens

    func marks(in paragraphs: [String]) async -> [Mark] {
        guard let engine else { return [] }
        return (try? await engine.call("marks", paragraphs)) ?? []
    }
    func set(lens value: Bool) { lens = value; put("lens", value) }
    private func loadTerms() async {
        guard let engine else { return }
        lensOff = Set((try? await engine.call("setting", "lensOff", [String]()) as [String]) ?? [])
        lensOwn = (try? await engine.call("setting", "lensOwn", [String]())) ?? []
    }
    func silence(_ term: String, _ silent: Bool) async { try? await engine?.tell("silence", term, silent); await loadTerms() }
    func addTerm(_ term: String) async { try? await engine?.tell("addTerm", term); await loadTerms() }
    func removeTerm(_ term: String) async { try? await engine?.tell("removeTerm", term); await loadTerms() }
    /// The sentence a mark is in, and a plainer one from the device's own model. Nil when there is none that can be trusted.
    func rewrite(_ mark: Mark, in paragraph: String) async -> (from: String, to: String?)? {
        guard let engine, let sentence: Sentence = try? await engine.call("sentence", paragraph, mark.start, mark.end) else { return nil }
        guard let to = await Neutral.rewrite(sentence.text, phrase: mark.text), to != sentence.text,
              let verdict: Verdict = try? await engine.call("checkRewrite", sentence.text, to), verdict.accepted else { return (sentence.text, nil) }
        return (sentence.text, to)
    }

    // MARK: the dictionary

    func define(_ word: String) async -> Meaning? {
        guard let engine else { return nil }
        return try? await engine.call("define", word)
    }
    func getDictionary() async {
        guard let engine, wordsLanded == nil else { return }
        guard !offline else { notice = tr("offline_on"); return }
        wordsLanded = 0
        let problem: String? = try? await engine.errand("getDictionary", progress: { p in
            Task { @MainActor in if self.wordsLanded != nil { self.wordsLanded = Double(p.landed) / Double(max(1, p.total)) } }
        })
        wordsLanded = nil
        dictionary = try? await engine.call("dictionary")
        notice = problem?.isEmpty == true ? tr("settings_downloaded") : tr(problem ?? "net_unreachable")
    }
    func removeDictionary() async {
        try? await engine?.tell("removeDictionary")
        dictionary = try? await engine?.call("dictionary")
    }

    // MARK: Today in History

    func set(history value: Bool) { showsHistory = value; put("todayInHistory", value); Task { await loadHistory() } }
    func loadHistory() async {
        guard let engine, showsHistory else { history = []; historyFailed = false; return }
        let answer: HistoryAnswer? = try? await engine.errand("history")
        history = answer?.events ?? []
        historyFailed = answer?.events == nil && !offline
    }

    // MARK: sources

    func has(_ source: Source) -> Bool { sources.contains { $0.id == source.id } }
    func toggle(_ source: Source) async {
        if has(source) { try? await engine?.tell("removeSource", source.id) } else { await add([source]) }
        await load()
    }
    func add(_ list: [Source]) async {
        try? await engine?.tell("addSources", list.map(\.asArgument))
        await load()
    }
    func quickSetup() async {
        await add(starters.filter { $0.quick == true })
        await refresh()
    }
    func add(address: String) async -> AddResult? {
        guard let engine, !offline else { return nil }
        let result: AddResult? = try? await engine.errand("addByUrl", [address])
        await load()
        return result
    }
    func importOpml(_ url: URL) async {
        let open = url.startAccessingSecurityScopedResource()
        defer { if open { url.stopAccessingSecurityScopedResource() } }
        var many = 0
        if let engine, let text = try? String(contentsOf: url, encoding: .utf8) { many = (try? await engine.call("importOpml", text)) ?? 0 }
        notice = many > 0 ? tr("edit_import_done", many) : tr("edit_import_failed")
        await load()
        if many > 0 { await refresh() }
    }
    func exportOpml() async -> String {
        guard let engine else { return "" }
        return (try? await engine.call("exportOpml")) ?? ""
    }

    // MARK: settings

    func set(theme value: String) { theme = value; put("theme", value); Task { await leaveGlance() } }
    func set(font value: String) { font = value; put("font", value) }
    func set(textScale value: Double) { textScale = value; put("textScale", value) }
    func set(images value: Bool) { images = value; put("images", value); Task { await setFront() } }
    func set(offline value: Bool) {
        offline = value
        put("offline", value)
        if !value { Task { await refreshIfStale() } }
    }
    func set(keepOffline value: Int) { keepOffline = value; put("keepOffline", value); Task { await keepText() } }
    func set(language value: String) {
        language = value
        put("language", value)
        Task { try? await loadWords(); objectWillChange.send() }
    }
    private func put(_ key: String, _ value: Any) { Task { try? await engine?.tell("set", key, value) } }

    // MARK: looks

    func shows(_ picture: String) -> Bool { !picture.isEmpty && images && !offline }

    /// The article's face, growing with the reader's own text size as well as Nooz's.
    func readingFont(_ size: Double) -> Font { .custom(["serif": "PTSerif-Regular", "print": "HylePrintRegular"][font] ?? "HyleGroteskClassicRegular", size: size * textScale, relativeTo: .body) }
    /// The same for UIKit, which grows it by the same measure.
    func readingFace(_ size: Double) -> UIFont {
        let name = ["serif": "PTSerif-Regular", "print": "HylePrintRegular"][font] ?? "HyleGroteskClassicRegular"
        return UIFontMetrics(forTextStyle: .body).scaledFont(for: UIFont(name: name, size: size * textScale) ?? .systemFont(ofSize: size * textScale))
    }
    var field: Color {
        switch theme {
        case "white": return Color(rgb: 0xFFFFFF)
        case "dark": return Color(rgb: 0x121212)
        case "paper": return Color(rgb: 0xF7F6F3)
        default: return Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(rgb: 0x121212) : UIColor(rgb: 0xF7F6F3) })
        }
    }
    /// The lens's line: Android's muted red, and a lighter one where that would sink into the dark.
    static let mark = UIColor { $0.userInterfaceStyle == .dark ? UIColor(rgb: 0xE0705C) : UIColor(rgb: 0xC0442F) }
    static func color(_ topic: String) -> Color {
        // The Android app's TopicPalette, chosen to stay apart for colour-blind readers.
        let colors: [String: UInt32] = ["politics": 0xDDCC77, "conflict": 0x882255, "business": 0x88CCEE, "tech": 0x332288, "science": 0x44AA99,
                                        "climate": 0x999933, "health": 0xCC6677, "culture": 0xAA4499, "sport": 0x117733]
        return Color(rgb: colors[topic] ?? 0xD9D9D9)
    }
}

extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(red: CGFloat(rgb >> 16 & 0xFF) / 255, green: CGFloat(rgb >> 8 & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    }
}
extension Color { init(rgb: UInt32) { self.init(UIColor(rgb: rgb)) } }
extension Font {
    /// The headline face, Hyle Print, as on Android's Stand and at the head of an article.
    static func headline(_ size: Double) -> Font { .custom("HylePrintRegular", size: size, relativeTo: size > 24 ? .title : .headline) }
    static func hyle(_ size: Double, bold: Bool = false, relativeTo style: Font.TextStyle = .body) -> Font { .custom(bold ? "HyleGroteskClassicBold" : "HyleGroteskClassicRegular", size: size, relativeTo: style) }
}
