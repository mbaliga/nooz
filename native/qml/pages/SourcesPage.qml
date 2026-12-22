import QtQuick 2.12
import QtQuick.Controls 2.12
import "../parts"

// The reader's sources, the catalogue to choose from, and any address of their own.
FocusScope {
    id: page
    readonly property bool isArticle: false
    property var mine: []
    property string typed: ""        // in the catalogue's own search
    property string region: ""        // "" is the reader's own list
    property var regions: []
    property var choices: []
    property string addError: ""
    property bool adding: false
    signal added()
    ListModel { id: rows }

    Component.onCompleted: {
        var seen = {}
        regions = app.session.starters.map(function (s) { return s.region }).filter(function (r) { return seen[r] ? false : (seen[r] = true) })
        load()
        if (!mine.length) region = regions[0]
    }
    onRegionChanged: load()
    onTypedChanged: load()
    Connections { target: app.session; onChanged: page.load() }

    function load() {
        mine = app.session.sources()
        var have = {}
        mine.forEach(function (s) { have[s.id] = s })
        var words = typed.trim().toLowerCase()
        var all = region === "" && words === "" ? mine : app.session.starters.filter(function (s) { return words !== "" || s.region === region })
        // A search looks through both what is chosen and what could be.
        if (words !== "") all = mine.filter(function (s) { return !app.session.starters.some(function (t) { return t.url === s.url }) }).concat(all)
        app.sync(rows, all.filter(function (s) { return words === "" || (s.title + " " + s.url).toLowerCase().indexOf(words) >= 0 }).map(function (s) {
            var own = have[app.session.sourceId(s.url)]
            return { sourceId: app.session.sourceId(s.url), title: s.title, url: s.url, region: s.region, chosen: !!own, error: own ? own.lastError : "" }
        }), "sourceId")
    }
    function toggle(s) {
        if (s.chosen) app.session.removeSource(s.sourceId)
        else app.session.addStarters([{ url: s.url, title: s.title, region: s.region }])
    }
    function add(url) {
        addError = ""
        choices = []
        adding = true
        app.session.addByUrl(url, function (r) {
            if (!page) return
            adding = false
            if (r.error) addError = app.tr(r.error)
            else if (r.choices) choices = r.choices
            else { page.added(); region = ""; app.say(app.tr("edit_added_named", [r.added])) }
        })
    }
    function done() { app.session.refresh(); app.back() }
    // Sources switched on here are fetched on the way out, however that happens.
    StackView.onDeactivating: app.session.refresh()

    Rectangle { anchors.fill: parent; color: theme.field }
    Header {
        id: header
        title: app.tr("sources_title")
        TextButton { objectName: "done"; label: app.tr("onboarding_done"); visible: page.mine.length > 0; onClicked: page.done() }
    }
    // Rows and form in one column, not a list with a header, because the form grows
    // and shrinks: an error, several feeds to pick from, the regions.
    Flickable {
        id: list
        objectName: "sourceList"
        readonly property alias count: repeated.count
        function itemAt(n) { return repeated.itemAt(n) }
        function show(n) { contentY = Math.max(0, Math.min(contentHeight - height, column.y + repeated.itemAt(n).y - height / 2)) }
        anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        contentHeight: column.height
        clip: true
        flickableDirection: Flickable.VerticalFlick
        ScrollBar.vertical: ScrollBar { }
        Column {
            id: column
            width: list.width
            Column {
                id: form
                width: list.width
                padding: theme.dp(16)
                spacing: theme.dp(10)
                readonly property real inner: width - theme.dp(32)
                Words { width: form.inner; dim: true; size: 13; text: app.tr("add_hint") }
                Row {
                    width: form.inner
                    spacing: theme.dp(8)
                    Field { id: address; objectName: "address"; width: parent.width - addButton.width - parent.spacing; label: app.tr("edit_feed_or_site_url"); inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase; onAccepted: addButton.clicked()
                        Connections { target: page; onAdded: address.text = "" } }
                    TextButton { id: addButton; objectName: "addButton"; filled: true; enabled: !page.adding; label: app.tr(page.adding ? "sources_checking" : "sources_add_button"); onClicked: if (address.text.trim() !== "" && !page.adding) page.add(address.text) }
                }
                Words { objectName: "addError"; width: form.inner; visible: page.addError !== ""; strong: true; size: 14; text: page.addError; Accessible.role: Accessible.AlertMessage; Accessible.name: text }
                Words { width: form.inner; visible: page.choices.length > 0; size: 14; text: app.tr("edit_pick_a_feed") }
                Repeater {
                    model: page.choices
                    TextButton { label: modelData.title; onClicked: page.add(modelData.url) }
                }
                Flow {
                    width: form.inner
                    spacing: theme.dp(8)
                    TextButton {
                        visible: app.host !== null && !!app.host.importFile
                        label: app.tr("edit_import_opml")
                        onClicked: app.host.importFile(function (text) {
                            var n = app.session.importOpml(text)
                            app.say(n ? app.tr("edit_import_done", [n]) : app.tr("edit_import_failed"))
                        })
                    }
                    TextButton {
                        objectName: "export"
                        visible: page.mine.length > 0
                        label: app.tr("edit_export_opml")
                        onClicked: {
                            var opml = app.session.exportOpml()
                            if (app.host && app.host.exportFile) app.host.exportFile("nooz-sources.opml", opml, function (ok) { app.say(app.tr(ok ? "export_done" : "export_failed")) })
                            else { app.copy(opml); app.say(app.tr("export_copied")) }
                        }
                    }
                }
                Field { id: filter; objectName: "sourceFilter"; width: form.inner; label: app.tr("edit_search_sources"); onTextChanged: page.typed = text }
                Flow {
                    width: form.inner
                    spacing: theme.dp(6)
                    Chip { objectName: "mineChip"; label: app.tr("list_topic_count", [app.tr("edit_selected"), page.mine.length]); checked: page.region === "" && filter.text === ""; onClicked: { filter.text = ""; page.region = "" } }
                    Repeater {
                        model: page.regions
                        Chip { objectName: "region_" + modelData; label: app.regionName(modelData); checked: page.region === modelData && filter.text === ""; onClicked: { filter.text = ""; page.region = modelData } }
                    }
                }
            }
            Repeater {
                id: repeated
                model: rows
                Press {
                    id: row
                    width: list.width
                    height: Math.max(theme.dp(60), text.height + theme.dp(20))
                    checkable: true
                    checked: model.chosen
                    label: model.title
                    onClicked: page.toggle(rows.get(index))
                    Column {
                        id: text
                        anchors { left: parent.left; right: mark.left; leftMargin: theme.dp(16); rightMargin: theme.dp(12); verticalCenter: parent.verticalCenter }
                        spacing: theme.dp(2)
                        Words { width: parent.width; text: model.title; size: 16; strong: model.chosen; Accessible.ignored: true }
                        Words {
                            width: parent.width
                            size: 12
                            dim: true
                            text: model.chosen && model.error ? app.tr(model.error) : model.url.replace(/^https:\/\/(www\.)?/, "").replace(/\/.*$/, "")
                        }
                    }
                    Rectangle {
                        id: mark
                        anchors { right: parent.right; rightMargin: theme.dp(16); verticalCenter: parent.verticalCenter }
                        width: theme.dp(28); height: width; radius: width / 2
                        color: model.chosen ? theme.ink : "transparent"
                        border { width: theme.dp(1.5); color: model.chosen ? theme.ink : theme.inkDim }
                        Icon { anchors.centerIn: parent; size: 18; name: model.chosen ? "check" : "plus"; color: model.chosen ? theme.field : theme.ink }
                    }
                    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: theme.dp(16); rightMargin: theme.dp(16) } height: 1; color: theme.line }
                }
            }
            Words {
                width: list.width
                padding: theme.dp(20)
                dim: true
                size: 13
                horizontalAlignment: Text.AlignHCenter
                text: rows.count ? "" : app.tr(page.region === "" && page.typed === "" ? "edit_nothing_selected_title" : "empty_no_results")
            }
        }
    }
}
