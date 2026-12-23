import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Window 2.12
import "pages"
import "parts"

// Nooz, native: the same app inside Ubuntu Touch's MainView and in a window on
// Linux. A host sets `unit`, `systemDark`, `version` and `host`, then calls start().
FocusScope {
    id: app

    property alias unit: theme.unit
    property alias systemDark: theme.systemDark
    property alias session: session
    property alias theme: theme
    property string version: ""
    /**
     * What only the platform can do, all optional:
     *   share(title, url), importFile(done(text)), exportFile(name, text, done(ok))
     */
    property var host: null

    readonly property bool wide: width >= theme.dp(840)
    readonly property bool rtl: session.i18n.rtl(session.language)
    readonly property bool alone: stack.depth === 1 && stand.fronted
    readonly property int depth: stack.depth
    readonly property Item page: stack.currentItem
    readonly property bool typing: app.Window.activeFocusItem !== null && app.Window.activeFocusItem !== undefined
                                   && app.Window.activeFocusItem.cursorPosition !== undefined

    LayoutMirroring.enabled: rtl
    LayoutMirroring.childrenInherit: true
    focus: true

    function start() { session.start() }
    function tr(key, args) { return session.i18n.text(session.language, key, args) }
    function topicName(key) { return tr("topic_" + key) }
    function regionName(key) { return tr("region_" + key.replace(/-/g, "_")) }
    function date(ms, format) { return new Date(ms).toLocaleDateString(Qt.locale(session.language.replace("-", "_")), format) }
    function when(ms) { return session.ago(ms) || date(ms, "d MMM") }

    // Moves a ListModel to `rows` with the fewest changes, so that a story being
    // read, or new ones arriving, does not throw the reader's place in the list.
    function sync(model, rows, key) {
        var wanted = {}
        rows.forEach(function (r) { wanted[r[key]] = true })
        for (var i = 0; i < rows.length; i++) {
            while (i < model.count && model.get(i)[key] !== rows[i][key] && !wanted[model.get(i)[key]]) model.remove(i)
            if (i < model.count && model.get(i)[key] === rows[i][key]) model.set(i, rows[i])
            else model.insert(i, rows[i])
        }
        while (model.count > rows.length) model.remove(model.count - 1)
    }

    function say(words) { toast.show(words) }

    function openStory(id, ids) {
        var story = session.story(id)
        if (!story) return
        session.markRead(id)
        var props = { story: story, ids: ids || [id] }
        if (stack.depth > 1 && stack.currentItem.isArticle) stack.replace(stack.currentItem, articlePage, props, StackView.Immediate)
        else stack.push(articlePage, props)
    }
    function openFront(id) { openStory(id, stand.frontIds()) }
    function openPage(component) {
        // Beside the list there is room for one page at a time; above it, pages stack.
        if (wide && stack.depth > 1) stack.pop(null, StackView.Immediate)
        stack.push(component)
    }
    function openSources() { openPage(sourcesPage) }
    function openSaved() { openPage(savedPage) }
    function openSettings() { openPage(settingsPage) }
    function openLoom() { openPage(loomPage) }
    function openWords() { stack.push(wordsPage) }
    function back() {
        if (stack.depth > 1 && stack.currentItem.closeSheet && stack.currentItem.closeSheet()) return true
        if (stack.depth > 1) { stack.pop(); return true }
        return stand.back()
    }

    function openLink(url) {
        if (!session.canOpen(url)) { say(tr("reader_no_link")); return }
        if (!Qt.openUrlExternally(url)) say(tr("link_cannot_open_here"))
    }
    function shareLink(title, url) {
        if (host && host.share) { host.share(title, url); return }
        copy(url)
        say(tr("link_copied"))
    }
    function copy(text) { clipboard.text = text; clipboard.selectAll(); clipboard.copy(); clipboard.text = "" }
    TextEdit { id: clipboard; visible: false }

    Theme {
        id: theme
        mode: session.pref("theme", "system")
        font: session.pref("font", "grotesk")
        textScale: session.pref("textScale", 1)
    }
    Session { id: session; systemLocale: Qt.locale().name }

    Rectangle { anchors.fill: parent; color: theme.field }

    StandPage {
        id: stand
        objectName: "stand"
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
        // The front page has the whole width until something is opened beside it.
        width: app.wide && !app.alone ? Math.min(theme.dp(440), app.width * 0.4) : app.width
        // Behind a page that covers it, it is not there for the keyboard or a screen reader either.
        enabled: app.wide || stack.depth === 1
        visible: app.wide || stack.depth === 1 || stack.busy
        focus: true
    }
    Rectangle { visible: app.wide && !app.alone; anchors { top: parent.top; bottom: parent.bottom; left: stand.right } width: 1; color: theme.line }

    StackView {
        id: stack
        anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
        anchors.left: app.wide ? stand.right : parent.left
        anchors.leftMargin: app.wide ? 1 : 0
        visible: (app.wide && !app.alone) || depth > 1 || busy
        clip: true
        initialItem: Item {
            property bool isArticle: false
            Words {
                anchors.centerIn: parent
                visible: app.wide
                width: parent.width - theme.dp(64)
                horizontalAlignment: Text.AlignHCenter
                dim: true
                text: app.tr("reader_select_article")
            }
        }
        onCurrentItemChanged: if (currentItem && depth > 1) currentItem.forceActiveFocus()
    }

    Component { id: articlePage; ArticlePage { } }
    Component { id: sourcesPage; SourcesPage { } }
    Component { id: savedPage; SavedPage { } }
    Component { id: settingsPage; SettingsPage { } }
    Component { id: loomPage; LoomPage { } }
    Component { id: wordsPage; WordsPage { } }

    Toast { id: toast; anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: theme.dp(32) } }

    Keys.onReleased: if (event.key === Qt.Key_Back && back()) event.accepted = true
    Shortcut { sequence: "Esc"; onActivated: app.back() }
    Shortcut { sequence: "Alt+Left"; onActivated: app.back() }
    Shortcut { sequence: "Ctrl+F"; onActivated: { while (stack.depth > 1 && !app.wide) stack.pop(StackView.Immediate); stand.search() } }
    Shortcut { sequence: "Ctrl+R"; onActivated: session.refresh() }
    Shortcut { sequence: "F5"; onActivated: session.refresh() }
    Shortcut { sequence: "Ctrl+,"; onActivated: app.openSettings() }

    Connections {
        target: Qt.application
        onStateChanged: if (Qt.application.state === Qt.ApplicationActive && session.store) session.refreshIfStale()
    }
}
