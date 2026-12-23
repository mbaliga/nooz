import QtQuick 2.12
import QtTest 1.2
import "../build/linux/qml"

// The app itself, on a real Qt, with a real database and a stand-in for the
// network, used the way a reader would use it.
Item {
    id: root
    width: 400
    height: 760

    property var pages: ({})
    property var asked: []
    function answer(url, options, done) {
        asked.push(url)
        var body = pages[url]
        reply.createObject(root, { act: function () { done(typeof body === "number" ? { status: body, body: "", url: url } : { status: body === undefined ? 0 : 200, body: body || "", url: url }) } })
    }
    Component { id: reply; Timer { property var act; interval: 5; running: true; onTriggered: { act(); destroy() } } }

    function story(n, title, text, hours) {
        return "<item><title>" + title + "</title><link>https://one.example/" + n + "</link><description>" + text + "</description><pubDate>"
            + new Date(Date.now() - hours * 3600000).toUTCString() + "</pubDate></item>"
    }
    function feed(items) { return "<rss version='2.0'><channel><title>The One Example</title>" + items.join("") + "</channel></rss>" }
    function page(words) {
        var p = ""
        for (var i = 1; i < 9; i++) p += "<p>" + words + ", paragraph " + i + ". The rest of this sentence is here so that it reads like one, and is long enough to be kept.</p>"
        return "<html><body><nav><a href='/'>Home</a></nav><article>" + p + "</article></body></html>"
    }

    News { id: news }
    Component { id: maker; App { width: root.width; height: root.height; version: "test" } }

    TestCase {
        id: suite
        name: "Nooz"
        when: windowShown
        property var app: null
        property string database: ""

        function make() {
            var a = createTemporaryObject(maker, root)
            verify(a, "App.qml loads")
            a.session.databaseName = database
            a.session.systemLocale = "en_GB"
            a.session.transport = root.answer
            a.start()
            return a
        }
        function init() {
            root.width = 400
            root.height = 760
            root.asked = []
            root.pages = {
                "https://one.example/feed": root.feed([
                    root.story("a", "Harbour reopens after the storm", "Ferries are running again.", 0.01),
                    root.story("b", "Parliament votes on the budget", "The minister spoke for an hour.", 0.02),
                    root.story("c", "Cricket: the final goes to the last over", "A long evening.", 0.03)]),
                "https://one.example/a": root.page("The harbour opened at dawn"),
                "https://one.example/b": 403
            }
            database = "nooz-test-" + Date.now() + "-" + Math.floor(Math.random() * 1e6)
            app = make()
        }
        function cleanup() {
            if (app) tryCompare(app.session, "refreshing", false)
            app = null
        }
        function test_00_an_empty_word_is_kept_as_one() {
            app.session.setPref("nothing", "")
            compare(app.session.store.setting("nothing", "missing"), "")
        }

        function find(name) {
            var it = findChild(app, name)
            verify(it, "there is a " + name)
            return it
        }
        function press(name) { var it = find(name); verify(it.visible && it.enabled, name + " can be pressed"); mouseClick(it) }
        /** The plain list, which is what these tests press in. */
        function listed() { app.session.setPref("view", "list") }
        function withStories() {
            listed()
            app.session.store.addSources([{ id: app.session.sourceId("https://one.example/feed"), url: "https://one.example/feed", title: "The One Example", region: "" }], Date.now())
            app.session.refresh()
            tryCompare(app.session, "refreshing", false)
            compare(app.session.sources()[0].lastError, "")
            tryCompare(find("stand"), "count", 3)
        }
        /** Long enough for a page to have slid in or out. */
        function settled() { wait(450) }
        /** The nth row of a list, brought into view. Qt 5.12 has no itemAtIndex. */
        function nth(list, n) {
            list.positionViewAtIndex(n, ListView.Center)
            list.currentIndex = n
            tryVerify(function () { return list.currentItem !== null })
            wait(250)
            return list.currentItem
        }
        // A picture in the job log, since a CI machine has no screen to look at.
        function picture(name) {
            wait(400)
            try { grabImage(app).save("shots/" + name + ".png") } catch (e) { console.log("no picture of " + name + ": " + e) }
        }

        function test_00_adding_an_address() {
            var got = null
            app.session.addByUrl("one.example/feed", function (r) { got = r })
            tryVerify(function () { return got !== null })
            compare(JSON.stringify(got), '{"added":"The One Example"}')
            compare(app.session.sources().length, 1)
            tryCompare(app.session, "workerReady", true)
            got = null
            app.session.addByUrl("https://one.example/feed", function (r) { got = r })
            tryVerify(function () { return got !== null }, 5000, "and with the parsing thread")
            compare(JSON.stringify(got), '{"added":"The One Example"}')
        }

        function test_01_a_first_run_has_two_ways_on_and_asks_the_network_nothing() {
            verify(find("empty").visible)
            verify(find("quickSetup").visible)
            compare(root.asked.length, 0)
            picture("1-first-run")
            press("quickSetup")
            compare(app.session.sources().length, 5)
            tryCompare(app.session, "refreshing", false)
            compare(root.asked.length, 5)
            compare(find("empty").state_, "unreachable")
        }

        function test_02_add_by_address_then_read() {
            app.openSources()
            settled()
            find("address").text = "one.example/feed"
            press("addButton")
            tryVerify(function () { return root.asked.length === 1 }, 5000, "the address was asked for")
            tryCompare(app.page, "adding", false)
            compare(app.page.addError, "")
            compare(app.session.sources().length, 1)
            compare(app.session.sources()[0].title, "The One Example")
            find("address").text = "nowhere at all"
            press("addButton")
            tryCompare(find("addError"), "text", app.tr("net_not_an_address"))
            press("done")
            tryCompare(app, "depth", 1)
            settled()
            tryCompare(find("stand"), "count", 3)
            verify(find("stand").fronted, "the front page comes first")
            compare(find("lead").item.title, "Harbour reopens after the storm")
            press("viewButton")
            verify(!find("stand").fronted)
            picture("2-list")
            var first = nth(find("stories"), 0)
            verify(first.mapToItem(app, 0, 0).y >= find("controls").mapToItem(app, 0, find("controls").height).y, "the first story is below the filters")

            var list = find("stories")
            mouseClick(nth(list, 0))
            tryCompare(app, "depth", 2)
            compare(app.page.story.title, "Harbour reopens after the storm")
            tryCompare(app.page, "loading", false)
            compare(app.page.paragraphs.length, 8)
            compare(findChild(app.page, "paragraph0").text.indexOf("The harbour opened at dawn"), 0)
            verify(app.session.story(app.page.story.id).read, "opening a story marks it read")
            settled()
            picture("3-article")
        }

        function test_03_the_next_story_and_one_whose_page_refuses() {
            withStories()
            var ids = find("stand").ids()
            app.openStory(ids[0], ids)
            tryCompare(app.page, "loading", false)
            app.page.go(1)
            tryVerify(function () { return app.page.story.title.indexOf("Parliament") === 0 })
            compare(app.depth, 2)
            tryCompare(app.page, "loading", false)
            compare(app.page.paragraphs.length, 0)
            verify(findChild(app.page, "missing").visible)
            compare(findChild(app.page, "paragraph0").text, "The minister spoke for an hour.")
            app.back()
            tryCompare(app, "depth", 1)
        }

        function test_04_saved_and_read_after_closing_with_no_network() {
            withStories()
            var ids = find("stand").ids()
            app.openStory(ids[0], ids)
            tryCompare(app.page, "loading", false)
            settled()
            mouseClick(findChild(app.page, "save"))
            verify(app.session.isSaved(ids[0]))
            app.session.setPref("theme", "dark")
            app.destroy()
            wait(50)
            root.pages = {}
            app = make()
            compare(app.theme.mode, "dark")
            app.session.setPref("offline", true)
            var before = root.asked.length
            app.session.removeSource(app.session.sources()[0].id)
            app.openSaved()
            settled()
            compare(find("savedList").count, 1)
            picture("4-saved-dark")
            mouseClick(nth(find("savedList"), 0))
            tryVerify(function () { return app.page.isArticle })
            tryCompare(app.page, "loading", false)
            compare(app.page.paragraphs.length, 8)
            compare(root.asked.length, before, "Offline asks the network nothing")
        }

        function test_05_search_and_filters() {
            withStories()
            press("searchButton")
            find("searchField").text = "minister"
            tryCompare(find("stand"), "count", 1)
            find("searchField").text = "no such words"
            tryCompare(find("stand"), "count", 0)
            compare(find("empty").state_, "search")
            press("showAll")
            tryCompare(find("stand"), "count", 3)
            var stand = find("stand")
            stand.topic = "sport"
            compare(stand.count, 1)
            stand.topic = ""
            app.session.markRead(stand.ids()[0])
            stand.unreadOnly = true
            compare(stand.count, 2)
            verify(app.back(), "back leaves the filter first")
            compare(stand.count, 3)
        }

        function test_06_the_list_keeps_its_place_when_stories_arrive() {
            withStories()
            var stand = find("stand")
            var ids = stand.ids()
            find("stories").currentIndex = 1
            root.pages["https://one.example/feed"] = root.feed([root.story("d", "Something new", "x", 0.001), root.story("a", "Harbour reopens after the storm", "y", 0.01),
                root.story("b", "Parliament votes on the budget", "z", 0.02), root.story("c", "Cricket: the final goes to the last over", "w", 0.03)])
            app.session.refresh()
            tryCompare(stand, "count", 4)
            compare(stand.ids().slice(1).join(), ids.join())
            compare(find("stories").currentIndex, 2, "the same story is still the one in hand")
        }

        function test_07_the_catalogue() {
            app.openSources()
            settled()
            press("region_india")
            var list = find("sourceList")
            compare(list.count, 42)
            find("sourceFilter").text = "bbc"
            tryVerify(function () { return list.count > 0 && list.count < 42 })
            picture("5-sources")
            list.show(0)
            verify(!list.itemAt(0).checked)
            mouseClick(list.itemAt(0))
            compare(app.session.sources().length, 1)
            verify(list.itemAt(0).checked)
            compare(app.session.importOpml(app.session.exportOpml()), 1)
        }

        function test_08_settings_language_and_direction() {
            withStories()
            app.openSettings()
            settled()
            picture("6-settings")
            press("larger")
            compare(app.theme.textScale, 1.1)
            app.session.setPref("language", "ar")
            verify(app.rtl)
            verify(app.tr("screen_settings") !== "Settings")
            app.back()
            settled()
            picture("7-arabic")
            app.session.setPref("language", "")
            compare(app.tr("screen_settings"), "Settings")
        }

        function test_09_the_loom_counts() {
            withStories()
            app.openStory(find("stand").ids()[0])
            app.back()
            tryCompare(app, "depth", 1)
            app.openLoom()
            settled()
            compare(find("loomTotals").text, app.tr("loom_inspector_read", [3, 1]) + " · " + app.tr("loom_source_one", [1]))
        }

        function test_10_wide_is_two_panes() {
            root.width = 1100
            withStories()
            verify(app.wide)
            var ids = find("stand").ids()
            app.openStory(ids[0], ids)
            tryCompare(app.page, "loading", false)
            verify(find("stand").visible && find("stand").enabled)
            app.openStory(ids[1], ids)
            compare(app.depth, 2)
            app.openStory(ids[0], ids)
            tryCompare(app.page, "loading", false)
            picture("9-wide")
        }

        function test_11_keyboard() {
            withStories()
            find("stories").forceActiveFocus()
            keyClick(Qt.Key_J)
            keyClick(Qt.Key_Return)
            tryCompare(app, "depth", 2)
            tryCompare(app.page, "loading", false)
            settled()
            keyClick(Qt.Key_S)
            verify(app.session.isSaved(app.page.story.id))
            keyClick(Qt.Key_Right)
            tryVerify(function () { return app.page.story.title.indexOf("Parliament") === 0 })
            keyClick(Qt.Key_Escape)
            tryCompare(app, "depth", 1)
        }

        function test_12_the_parsing_thread_answers() {
            tryCompare(app.session, "workerReady", true)
        }

        function test_14_the_front_page() {
            news.fill(app.session)
            var stand = find("stand")
            verify(stand.fronted)
            compare(find("lead").item.id, "n0")
            compare(find("front").columns, 1)
            verify(find("frontEnd").text.indexOf("16") > 0)
            picture("a1-front-phone")
            var front = find("front")
            front.contentY = 620
            picture("a2-front-phone-below")
            front.contentY = front.contentHeight - front.height
            picture("a3-front-phone-end")
            // A topic's own list, and Back returns to the page.
            stand.topic = "politics"
            verify(!stand.fronted)
            compare(stand.count, 3)
            verify(app.back())
            verify(stand.fronted)
            // The next story is the one that comes next on the page.
            front.contentY = 0
            wait(50)
            mouseClick(find("lead"))
            tryCompare(app, "depth", 2)
            compare(app.page.ids[1], "n1")
            app.back()
            settled()
            verify(find("lead").read)
            // Everything, and it is remembered.
            front.allChosen()
            compare(stand.count, 16)
            compare(app.session.store.setting("view", ""), "list")
        }

        function test_15_the_front_page_where_there_is_room() {
            root.width = 1180
            root.height = 820
            news.fill(app.session)
            compare(find("front").columns, 3)
            picture("b1-front-wide")
            find("front").contentY = 560
            picture("b2-front-wide-below")
            find("front").contentY = 0
            app.session.setPref("theme", "dark")
            root.width = 820
            root.height = 1100
            tryCompare(find("front"), "columns", 2)
            picture("b3-front-tablet-dark")
            root.width = 1180
            root.height = 820
            app.session.setPref("theme", "system")
            wait(50)
            mouseClick(find("lead"))
            tryCompare(app, "depth", 2)
            compare(find("front").columns, 1)
            settled()
            picture("b4-front-beside")
        }

        function test_16_the_lens() {
            news.fill(app.session)
            app.openStory("n1", ["n1"])
            tryCompare(app.page, "loading", false)
            settled()
            compare(app.page.marks.length, 0, "off until it is switched on")
            mouseClick(findChild(app.page, "lens"))
            compare(app.page.marks.map(function (m) { return m.text }).join(), "slammed,so-called,critics say,utterly,dramatic,Reportedly")
            var first = findChild(app.page, "paragraph0")
            tryVerify(function () { return first.underlines(first.marks[0]).length === 1 })
            picture("c1-lens")
            var at = first.underlines(first.marks[0])[0]
            verify(at.to - at.from > 20, "the line is as long as the word")
            mouseClick(first, (at.from + at.to) / 2, at.y + at.h / 2)
            var note = findChild(app.page, "note")
            verify(note.open)
            compare(note.mark.term, "slammed")
            compare(findChild(note, "why").text, app.tr("lens_loaded_verb"))
            picture("c2-lens-mark")
            mouseClick(findChild(note, "silence"))
            verify(!note.open)
            compare(app.page.marks.length, 5)
            mouseClick(findChild(app.page, "markCount"))
            verify(note.open)
            app.session.setPref("theme", "dark")
            picture("c3-lens-all-dark")
            verify(app.back(), "back closes the note first")
            compare(app.depth, 2)
            verify(!note.open)
            // Pressed beside a mark, nothing is asked.
            mouseClick(first, 4, at.y + at.h / 2)
            verify(!note.open)

            app.session.setPref("theme", "system")
            app.openWords()
            settled()
            find("ownWord").text = "harbour"
            press("addWord")
            compare(app.session.pref("lensOwn", []).join(), "harbour")
            verify(!find("term_slammed").checked)
            mouseClick(find("term_blasted"))
            compare(app.session.pref("lensOff", []).join(), "slammed,blasted")
            picture("c4-words")
            find("wordFilter").text = "critics"
            verify(findChild(app.page, "term_critics say") !== null)
        }

        function test_17_the_dictionary() {
            news.fill(app.session)
            root.pages[app.session.dictionary.url] = JSON.stringify({ harbor: "1. A station for rest and entertainment; a place of security. 2. (Glass Works) A mixing box. Syn. -- Haven; port. 1. To afford lodging to. 2. To entertain.", quiet: "In a state of rest." })
            app.openSettings()
            settled()
            var said = null
            app.session.getDictionary(function (e) { said = e })
            tryVerify(function () { return said !== null })
            compare(said, "")
            verify(app.session.hasDictionary)
            var asked = root.asked.length
            app.back()
            settled()
            app.openStory("n1", ["n1"])
            tryCompare(app.page, "loading", false)
            settled()
            app.page.look("harbour")
            var note = findChild(app.page, "note")
            compare(note.found.word, "harbor")
            compare(note.found.senses.length, 5)
            picture("d1-meaning")
            app.back()
            // A press that is held finds the word under it.
            var p = findChild(app.page, "paragraph0")
            mousePress(p, 30, 14)
            tryCompare(note, "open", true, 3000)
            mouseRelease(p, 30, 14)
            compare(note.kind, "word")
            verify("The minister slammed".indexOf(note.word) >= 0, note.word)
            compare(note.found, null)
            compare(root.asked.length, asked, "looking a word up asks nobody")
            app.session.removeDictionary()
            compare(app.session.store.wordCount(), 0)
        }

        function test_18_today_in_history() {
            var d = new Date(), two = function (n) { return (n < 10 ? "0" : "") + n }
            var url = "https://api.wikimedia.org/feed/v1/wikipedia/en/onthisday/selected/" + two(d.getMonth() + 1) + "/" + two(d.getDate())
            news.fill(app.session)
            root.pages[url] = JSON.stringify({ selected: [
                { year: 1972, text: "Sixteen survivors of an air crash in the Andes (pictured) were found after 72 days.", pages: [{ content_urls: { desktop: { page: "https://en.wikipedia.org/wiki/X" } } }] },
                { year: 1947, text: "The transistor was first demonstrated at Bell Laboratories.", pages: [] },
                { year: 1783, text: "George Washington resigned as commander-in-chief of the Continental Army.", pages: [] }] })
            compare(root.asked.indexOf(url), -1, "never asked for until it is switched on")
            verify(!find("history").visible)
            app.openSettings()
            settled()
            find("settings").contentY = 420
            picture("e1-settings")
            press("historyToggle")
            tryVerify(function () { return app.session.history.length === 3 })
            compare(app.session.history[0].year, 1783)
            app.back()
            settled()
            verify(find("history").visible)
            find("front").contentY = find("history").mapToItem(find("front").contentItem, 0, 0).y - 200
            picture("e2-history")
            root.width = 1180
            root.height = 820
            // Under the lead, not in a column of its own: the eye finds it after the first story.
            tryVerify(function () { return find("front").columns === 3 })
            compare(find("history").y, find("lead").height)
            compare(find("history").width, find("lead").width)
            find("front").contentY = 360
            picture("e3-history-wide")
        }

        function test_19_the_loom_by_days() {
            news.fill(app.session)
            var now = Date.now();
            ["n0", "n1", "n2", "n4", "n10"].forEach(function (id) { app.session.store.markRead(id, now) })
            app.session.changed()
            mouseClick(find("dayBar"))
            settled()
            compare(app.page.view.woven.read, 5)
            wait(900)
            picture("f1-loom")
            app.page.next(1)
            compare(app.page.chosen, "politics")
            picture("f2-loom-politics")
            mouseClick(find("contrast"))
            compare(app.page.view.contrast.rows[0].topic, "politics")
            picture("f3-contrast")
            press("byGap")
            compare(app.page.order, "gap")
            app.session.setPref("theme", "dark")
            press("span7")
            compare(app.page.span, 7)
            mouseClick(find("woven"))
            root.width = 1100
            wait(1000)
            picture("f4-loom-wide-dark")
            verify(!find("later").enabled)
        }

        // The app's own request function against a server the test script starts.
        function test_13_the_real_network() {
            app.session.transport = null
            var base = "http://127.0.0.1:8765/"
            var got = null
            function ask(path, options) { got = null; app.session.get(base + path, options, function (r) { got = r }); tryVerify(function () { return got !== null }, 8000) }
            var usual = { kind: "feed", timeoutMs: 5000, maxBytes: 100000 }
            ask("feed.xml", usual)
            compare(got.status, 200)
            verify(got.body.indexOf("Zażółć") > 0, "UTF-8 arrives whole")
            ask("missing", usual)
            compare(got.status, 404)
            ask("moved", usual)
            compare(got.status, 200)
            ask("large", usual)
            compare(got.status, 0)
            ask("slow", { kind: "page", timeoutMs: 700, maxBytes: 100000 })
            compare(got.status, 0)
            app.session.setPref("offline", true)
            ask("feed.xml", usual)
            compare(got.status, 0)
        }
    }
}
