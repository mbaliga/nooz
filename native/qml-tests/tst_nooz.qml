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
        function withStories() {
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
            picture("2-stand")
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
            compare(find("loomTotals").text, app.tr("loom_inspector_read", [3, 1]))
            picture("8-loom")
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
