import QtQuick 2.12
import QtQuick.Controls 2.12
import "../parts"

// The first page: what flowed in, newest first, with ways to narrow it.
FocusScope {
    id: stand
    property bool searching: false
    property string query: ""
    property string topic: ""
    property bool unreadOnly: false
    property var present: []          // topics that have a story, in the catalogue's order
    property int held: 0              // stories on the device, whatever the filter
    property int sourceCount: 0
    readonly property alias count: stories.count
    readonly property bool filtered: topic !== "" || unreadOnly || query !== ""

    function search() { searching = true; field.forceActiveFocus() }
    function endSearch() { searching = false; field.text = ""; list.forceActiveFocus() }
    function clearFilter() { topic = ""; unreadOnly = false; endSearch() }
    function back() {
        if (searching) { endSearch(); return true }
        if (filtered) { clearFilter(); return true }
        return false
    }

    onQueryChanged: load()
    onTopicChanged: load()
    onUnreadOnlyChanged: load()
    Connections { target: app.session; onChanged: stand.load() }

    ListModel { id: stories }
    function row(s) {
        return { storyId: s.id, headline: s.title, source: s.sourceTitle, topic: s.topic, summary: s.summary, image: s.image, published: s.publishedAt, read: s.read, saved: s.saved }
    }
    function load() {
        app.sync(stories, app.session.stories({ topic: topic, unread: unreadOnly, query: query }).map(row), "storyId")

        var day = app.session.today()
        var flow = app.session.flow(day, day + 86400000)
        bar.flow = flow
        var seen = {}
        app.session.flow(0, app.session.now() + 86400000).forEach(function (f) { seen[f.topic] = true })
        present = app.session.topics.map(function (t) { return t.key }).filter(function (k) { return seen[k] })
        held = app.session.storyCount()
        sourceCount = app.session.sources().length
    }
    function ids() { var out = []; for (var i = 0; i < stories.count; i++) out.push(stories.get(i).storyId); return out }
    function open(index) {
        if (index < 0 || index >= stories.count) return
        list.currentIndex = index
        app.openStory(stories.get(index).storyId, ids())
    }

    Item {
        id: masthead
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: theme.dp(64)
        Column {
            anchors { left: parent.left; leftMargin: theme.dp(16); verticalCenter: parent.verticalCenter }
            Text { text: "Nooz"; color: theme.ink; font { family: theme.wordmark; pixelSize: theme.dp(28) } Accessible.role: Accessible.Heading; Accessible.name: "Nooz" }
            Words { text: app.date(app.session.now(), "dddd, d MMMM"); size: 11; dim: true }
        }
        Row {
            anchors { right: parent.right; rightMargin: theme.dp(4); verticalCenter: parent.verticalCenter }
            IconButton { objectName: "searchButton"; icon: "search"; label: app.tr("list_search"); onClicked: stand.searching ? stand.endSearch() : stand.search() }
            IconButton { objectName: "savedButton"; icon: "saved"; label: app.tr("saved_title"); onClicked: app.openSaved() }
            IconButton { objectName: "sourcesButton"; icon: "sources"; label: app.tr("list_open_sources"); onClicked: app.openSources() }
            IconButton { objectName: "settingsButton"; icon: "settings"; label: app.tr("list_settings"); onClicked: app.openSettings() }
        }
    }

    Item {
        id: searchRow
        anchors { top: masthead.bottom; left: parent.left; right: parent.right }
        height: stand.searching ? theme.dp(56) : 0
        visible: stand.searching
        Field {
            id: field
            objectName: "searchField"
            anchors { left: parent.left; right: parent.right; leftMargin: theme.dp(16); rightMargin: theme.dp(16) }
            label: app.tr("list_search")
            inputMethodHints: Qt.ImhNoAutoUppercase
            onTextChanged: settle.restart()
            onAccepted: { settle.stop(); stand.query = text; list.forceActiveFocus() }
            Timer { id: settle; interval: 200; onTriggered: stand.query = field.text }
        }
    }

    // How far the fetch has got, in words' worth of a line.
    Rectangle {
        anchors { left: parent.left; bottom: searchRow.bottom }
        z: 3
        height: theme.dp(2)
        color: theme.ink
        visible: app.session.refreshing
        width: app.session.total ? parent.width * app.session.landed / app.session.total : 0
    }

    ListView {
        id: list
        objectName: "stories"
        anchors { top: controls.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        clip: true
        focus: true
        model: stories
        currentIndex: -1
        keyNavigationEnabled: true
        activeFocusOnTab: true
        cacheBuffer: theme.dp(600)
        Accessible.role: Accessible.List
        Accessible.name: app.tr("stand_title")
        Keys.onReturnPressed: stand.open(currentIndex)
        Keys.onEnterPressed: stand.open(currentIndex)
        ScrollBar.vertical: ScrollBar { }

        property bool pulled: false
        onContentYChanged: if (dragging) pulled = verticalOvershoot < -theme.dp(72)
        onDragEnded: if (pulled) { pulled = false; app.session.refresh() }

        delegate: StoryRow {
            width: list.width
            headline: model.headline; source: model.source; topic: model.topic; summary: model.summary
            image: model.image; published: model.published; read: model.read; saved: model.saved
            current: ListView.isCurrentItem && (app.wide || list.activeFocus)
            onClicked: stand.open(index)
        }
        footer: Item {
            width: list.width
            height: stories.count ? theme.dp(88) : 0
            visible: stories.count > 0
            Words { anchors.centerIn: parent; width: parent.width - theme.dp(48); horizontalAlignment: Text.AlignHCenter; dim: true; size: 13; text: app.tr("list_end", [stories.count]) }
        }
    }

    Words {
        anchors { horizontalCenter: list.horizontalCenter; top: list.top; topMargin: theme.dp(8) }
        visible: list.dragging && list.verticalOvershoot < -theme.dp(30) && !app.session.offline
        size: 12
        dim: true
        text: app.tr(list.pulled ? "pull_release" : "pull_more")
    }

    QtObject { id: bar; property var flow: [] }
    // Above the list rather than its header: a ListView does not make room for a
    // header that grows after its rows are there.
    Item {
        id: controls
        objectName: "controls"
        anchors { top: searchRow.bottom; left: parent.left; right: parent.right }
        visible: stand.held > 0
        height: stand.held > 0 ? band.height : 0
        Column {
            id: band
            width: parent.width
            FlowBar { width: parent.width; flow: bar.flow; visible: bar.flow.length > 0; onClicked: app.openLoom() }
            Flickable {
                width: parent.width
                height: theme.dp(48)
                contentWidth: chips.width + theme.dp(32)
                flickableDirection: Flickable.HorizontalFlick
                clip: true
                Row {
                    id: chips
                    x: theme.dp(16)
                    spacing: theme.dp(6)
                    Chip { objectName: "unreadChip"; label: app.tr("list_unread"); checked: stand.unreadOnly; onClicked: stand.unreadOnly = !stand.unreadOnly }
                    Repeater {
                        model: stand.present
                        Chip { label: app.topicName(modelData); swatch: theme.topicColor(modelData); checked: stand.topic === modelData; onClicked: stand.topic = stand.topic === modelData ? "" : modelData }
                    }
                }
            }
            Words {
                x: theme.dp(16)
                width: parent.width - theme.dp(32)
                visible: text !== ""
                bottomPadding: theme.dp(8)
                size: 13
                dim: true
                text: app.session.offline ? app.tr("offline_on")
                    : app.session.refreshing ? app.tr("list_fetching")
                    : app.session.lastResult && app.session.lastResult.failed ? app.tr("fetch_some_failed", [app.session.lastResult.failed, app.session.lastResult.tried]) : ""
            }
        }
    }

    // Nothing to list, and what to do about it.
    Column {
        id: empty
        objectName: "empty"
        visible: stories.count === 0
        anchors { left: parent.left; right: parent.right; leftMargin: theme.dp(24); rightMargin: theme.dp(24); verticalCenter: list.verticalCenter }
        spacing: theme.dp(16)
        readonly property string state_: stand.sourceCount === 0 ? "first" : stand.query !== "" ? "search" : stand.held > 0 && stand.unreadOnly && stand.topic === "" ? "read"
            : stand.held > 0 ? "filter" : app.session.refreshing ? "fetching" : app.session.offline ? "offline"
            : app.session.lastResult && app.session.lastResult.failed === app.session.lastResult.tried ? "unreachable" : "quiet"
        Words {
            width: parent.width
            size: 24
            strong: true
            horizontalAlignment: Text.AlignHCenter
            text: ({ first: app.tr("onboarding_headline"), search: app.tr("empty_no_results"), read: app.tr("list_nothing_unread"), filter: app.tr("empty_filter_title"),
                     fetching: app.tr("onboarding_loading"), offline: app.tr("reading_offline"), unreachable: app.tr("empty_unreachable_title"), quiet: app.tr("empty_quiet_title") })[empty.state_]
        }
        Words {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            dim: true
            visible: text !== ""
            text: ({ first: app.tr("first_body"), offline: app.tr("offline_on"), unreachable: app.tr("empty_unreachable_body") })[empty.state_] || ""
        }
        TextButton { objectName: "quickSetup"; anchors.horizontalCenter: parent.horizontalCenter; visible: empty.state_ === "first"; filled: true; label: app.tr("quick_setup_five"); onClicked: app.session.quickSetup() }
        TextButton { anchors.horizontalCenter: parent.horizontalCenter; visible: empty.state_ === "first"; label: app.tr("onboarding_choose_sources"); onClicked: app.openSources() }
        TextButton { objectName: "showAll"; anchors.horizontalCenter: parent.horizontalCenter; visible: empty.state_ === "search" || empty.state_ === "read" || empty.state_ === "filter"; label: app.tr("list_show_all_click"); onClicked: stand.clearFilter() }
        TextButton { anchors.horizontalCenter: parent.horizontalCenter; visible: empty.state_ === "unreachable" || empty.state_ === "quiet"; filled: true; label: app.tr("list_fetch_now"); onClicked: app.session.refresh() }
        TextButton { anchors.horizontalCenter: parent.horizontalCenter; visible: empty.state_ === "offline"; label: app.tr("offline_turn_off"); onClicked: { app.session.setPref("offline", false); app.session.refresh() } }
    }

    Shortcut { sequence: "J"; enabled: stand.enabled && !app.typing; onActivated: list.currentIndex = Math.min(stories.count - 1, list.currentIndex + 1) }
    Shortcut { sequence: "K"; enabled: stand.enabled && !app.typing; onActivated: list.currentIndex = Math.max(0, list.currentIndex - 1) }
}
