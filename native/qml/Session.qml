import QtQuick 2.12
import QtQuick.LocalStorage 2.0
import "../build/nooz.js" as Core

// Everything the screens show and do, over the core in native/src: the store on
// this device, the network, and the thread that reads what comes back.
Item {
    id: session

    /** Stories, sources, saved stories or read marks are not what they were. */
    signal changed()

    property var store: null
    property var fetcher: null
    property var prefs: ({})
    property string systemLocale: ""
    /** For tests: function (url, options, done) in place of the network. */
    property var transport: null
    property string databaseName: "nooz"

    property bool refreshing: false
    property int landed: 0
    property int total: 0
    /** How the last fetch ended: { added, tried, failed }, or null before the first. */
    property var lastResult: null
    property int keeping: 0

    readonly property var i18n: Core.Nooz.createI18n(Core.Nooz.STRINGS, Core.Nooz.LOCALES)
    readonly property var locales: Core.Nooz.LOCALES
    readonly property var topics: Core.Nooz.TOPICS
    readonly property var starters: Core.Nooz.STARTERS
    readonly property string language: pref("language", "") !== "" ? pref("language", "") : i18n.match(systemLocale)
    readonly property bool offline: pref("offline", false)

    function now() { return Date.now() }

    function start() {
        store = Core.Nooz.createStore(LocalStorage.openDatabaseSync(databaseName, "", "Nooz", 50000000))
        fetcher = Core.Nooz.createFetcher(get, store, now, offload)
        var loaded = {}
        var keys = ["theme", "font", "textScale", "images", "offline", "keepOffline", "language", "lastRefresh", "view", "lens", "lensOff", "lensOwn", "todayInHistory", "dictionary"]
        keys.forEach(function (k) { var v = store.setting(k, undefined); if (v !== undefined) loaded[k] = v })
        prefs = loaded
        askHistory()
        worker.sendMessage({ id: 0, job: { kind: "discover", body: "", url: "" } })
        changed()
        refreshIfStale()
    }

    // ---- settings
    function pref(key, fallback) { var v = prefs[key]; return v === undefined ? fallback : v }
    function setPref(key, value) {
        store.set(key, value)
        var next = {}
        for (var k in prefs) next[k] = prefs[k]
        next[key] = value
        prefs = next
    }

    // ---- network. Every request of the app's own goes through get().
    function get(url, options, done) {
        if (offline) { done({ status: 0, body: "", url: url }); return }
        if (transport) { transport(url, options, done); return }
        var xhr = new XMLHttpRequest()
        var timer = deadline.createObject(session, { interval: options.timeoutMs })
        var settled = false
        function settle(status, body) {
            if (settled) return
            settled = true
            timer.destroy()
            done({ status: status, body: body, url: xhr.responseURL || url })
        }
        // Never from inside one of the request's own signals: Qt 5 crashes on that.
        function drop() { settle(0, ""); Qt.callLater(function () { xhr.abort() }) }
        timer.triggered.connect(drop)
        xhr.onreadystatechange = function () {
            if (settled) return
            if (xhr.readyState === XMLHttpRequest.HEADERS_RECEIVED && Number(xhr.getResponseHeader("Content-Length") || 0) > options.maxBytes) {
                drop()
            } else if (xhr.readyState === XMLHttpRequest.DONE) {
                var body = xhr.responseText || ""
                settle(body.length > options.maxBytes ? 0 : xhr.status, body.length > options.maxBytes ? "" : body)
            }
        }
        xhr.open("GET", url)
        if (options.accept) xhr.setRequestHeader("Accept", options.accept)
        // Qt keeps "User-Agent" for itself, so this is the header Wikimedia reads instead.
        if (options.agent) xhr.setRequestHeader("Api-User-Agent", options.agent)
        xhr.send()
    }
    Component { id: deadline; Timer { running: true; repeat: false } }

    // ---- parsing, off the thread that draws
    property var waiting: ({})
    property int jobs: 0
    property bool workerReady: false
    function offload(job, done) {
        if (!workerReady) { done(Core.Nooz.work(job)); return }
        jobs += 1
        waiting[jobs] = done
        worker.sendMessage({ id: jobs, job: job })
    }
    WorkerScript {
        id: worker
        source: "../build/worker.js"
        onMessage: {
            // The first answer only says that the thread is there. Without it, work is done here.
            if (messageObject.id === 0) { session.workerReady = true; return }
            var done = session.waiting[messageObject.id]
            delete session.waiting[messageObject.id]
            if (done) done(messageObject.result)
        }
    }

    // ---- sources
    function sources() { return store ? store.sources() : [] }
    function sourceId(url) { return Core.Nooz.sourceId(url) }
    function addStarters(list) {
        store.addSources(list.map(function (s) { return { id: sourceId(s.url), url: s.url, title: s.title, region: s.region } }), now())
        changed()
    }
    function quickSetup() { addStarters(starters.filter(function (s) { return s.quick })); refresh() }
    function removeSource(id) { store.removeSource(id); changed() }
    /** done({ added }), done({ choices }) or done({ error }) with a key for the words. */
    function addByUrl(input, done) {
        if (offline) { done({ error: "net_offline" }); return }
        fetcher.addByUrl(input, function (r) { if (r.added) changed(); done(r) })
    }
    /** How many sources an OPML file held, 0 when it is not one. */
    function importOpml(text) {
        var list = Core.Nooz.parseOpml(text)
        if (list.length) { store.addSources(list, now()); changed(); refresh() }
        return list.length
    }
    function exportOpml() { return Core.Nooz.writeOpml(sources()) }

    // ---- stories
    function stories(options) { return store ? store.stories(options) : [] }
    function story(id) { return store ? store.story(id) : null }
    function storyCount() { return store ? store.count() : 0 }
    function saved() { return store ? store.saved() : [] }
    /** The front page, set for so many stories under the lead. Null when there is nothing on the device. */
    function frontPage(seconds) { return Core.Nooz.frontPage(stories({ limit: 400 }), { pictures: pref("images", true) && !offline, seconds: seconds }) }
    function inColumns(sections, count) { return Core.Nooz.inColumns(sections, count) }
    function flow(from, until) { return store ? store.flow(from, until) : [] }
    function today() { return Core.Nooz.dayStart(now()) }
    function markRead(id) { store.markRead(id, now()); changed() }
    function setSaved(id, on) { if (on) store.save(id, now()); else store.unsave(id); changed() }
    function isSaved(id) { return store.isSaved(id) }
    function article(story, done) { fetcher.article(story, done) }
    function minutes(paragraphs) { return Core.Nooz.readingMinutes(paragraphs) }
    function ago(then) { return Core.Nooz.ago(then, now()) }
    function canOpen(link) { return Core.Nooz.checkTarget(link).ok }

    // ---- the Loom
    function loom(span, back, order) { return store.loom(now(), span, back, order) }
    function spoken(woven, sources) { return Core.Nooz.spoken(function (key, args) { return i18n.text(language, key, args) }, woven, sources) }
    function topicAt(woven, x, y) { return Core.Nooz.topicAt(woven, x, y) }
    function compact(count) { return Core.Nooz.compact(count) }
    readonly property var ease: Core.Nooz.EASE

    // ---- the lens
    readonly property bool lens: pref("lens", false)
    readonly property var lexicon: Core.Nooz.LEXICON
    function marks(paragraphs) { return Core.Nooz.marksIn(paragraphs, { off: pref("lensOff", []), own: pref("lensOwn", []) }) }
    function silence(term, silent) {
        var off = pref("lensOff", []).filter(function (t) { return t !== term })
        setPref("lensOff", silent ? off.concat([term]) : off)
    }
    function addTerm(term) { setPref("lensOwn", Core.Nooz.tidyTerms(pref("lensOwn", []).concat([term]))) }
    function removeTerm(term) { setPref("lensOwn", pref("lensOwn", []).filter(function (t) { return t !== term })) }

    // ---- the dictionary
    readonly property var dictionary: Core.Nooz.DICTIONARY
    readonly property bool hasDictionary: pref("dictionary", "") !== ""
    /** Below 0 when nothing is being downloaded; else how much of it has been put away. */
    property real wordsLanded: -1
    function wordAt(text, at) { return Core.Nooz.wordAt(text, at) }
    /** { word, senses }, or null when the dictionary has nothing for it. */
    function define(word) {
        var found = store.define(word)
        return found ? { word: found.word, senses: Core.Nooz.parseMeaning(found.meaning) } : null
    }
    function getDictionary(done) {
        if (wordsLanded >= 0) return
        if (offline) { done("offline_on"); return }
        wordsLanded = 0
        fetcher.dictionary(function (fn) { soon.next = fn; soon.start() }, function (n, of) { if (session) wordsLanded = n / of }, function (error) {
            if (!session) return
            wordsLanded = -1
            setPref("dictionary", store.setting("dictionary", ""))
            done(error)
        })
    }
    function removeDictionary() { setPref("dictionary", ""); store.forgetWords() }
    // Between two slices the screen gets to draw.
    Timer { id: soon; property var next; interval: 1; onTriggered: { var fn = next; next = null; fn() } }

    // ---- Today in History
    property var history: []
    property string historyError: ""
    readonly property string historyCredit: Core.Nooz.HISTORY_CREDIT
    readonly property string historyPage: Core.Nooz.HISTORY_PAGE
    function askHistory() {
        if (!pref("todayInHistory", false)) { history = []; historyError = ""; return }
        fetcher.history(function (r) {
            if (!session || !pref("todayInHistory", false)) return
            history = r.events || []
            historyError = r.error && !offline ? r.error : ""
        })
    }

    function refresh() {
        if (refreshing || offline || !store || !store.sources().length) return
        refreshing = true
        landed = 0
        total = store.sources().length
        fetcher.refresh(function (done, all) { if (!session) return; landed = done; total = all; changed() }, function (result) {
            if (!session) return
            refreshing = false
            lastResult = result
            if (result.failed < result.tried) setPref("lastRefresh", now())
            changed()
            keepText()
            askHistory()
        })
    }
    /** On opening the app, and on coming back to it after an hour or more. */
    function refreshIfStale() { if (now() - pref("lastRefresh", 0) > 3600000) refresh() }

    function keepText() {
        var many = pref("keepOffline", 0)
        if (!many || keeping || offline) return
        keeping = 1
        fetcher.keepForOffline(many, function () {}, function () { keeping = 0 })
    }
}
