import QtQuick 2.12
import QtQuick.Controls 2.12
import "../parts"

// A day, or a span of days, two ways: woven, where what flowed falls to a waist and
// only what was read comes out below, and in contrast, topic by topic. Drawn from
// what is on this device and nothing else.
FocusScope {
    id: page
    readonly property bool isArticle: false
    property int span: 1
    property int back: 0
    property string order: "flowed"
    property bool contrasted: false
    property var view: null             // store.loom()'s answer
    property string chosen: ""          // a topic
    readonly property var stream: view ? view.woven.bands.filter(function (b) { return b.topic === chosen })[0] || null : null

    function load() { view = app.session.loom(span, back, order) }
    function go(step) { back = Math.max(0, back + step) }
    function next(step) {
        var all = app.session.topics.map(function (t) { return t.key }).filter(function (k) { return view.woven.bands.some(function (b) { return b.topic === k }) })
        chosen = all.length ? all[(all.indexOf(chosen) + step + all.length + (chosen === "" && step < 0 ? 1 : 0)) % all.length] : ""
    }
    Component.onCompleted: { load(); Qt.callLater(woven.reveal) }
    onSpanChanged: { back = 0; chosen = ""; load(); woven.reveal() }
    onBackChanged: { chosen = ""; load(); woven.reveal() }
    onOrderChanged: load()
    Connections { target: app.session; onChanged: page.load() }

    Rectangle { anchors.fill: parent; color: theme.field }
    Header { id: header; title: app.tr("screen_loom") }

    Column {
        id: head
        anchors { top: header.bottom; topMargin: theme.dp(8); horizontalCenter: parent.horizontalCenter }
        width: Math.min(parent.width - theme.dp(24), theme.dp(720))
        Item {
            width: parent.width
            height: theme.dp(44)
            IconButton { objectName: "earlier"; anchors.left: parent.left; icon: "earlier"; enabled: page.view !== null && page.view.earlier; label: app.tr("loom_earlier"); onClicked: page.go(1) }
            Words {
                objectName: "loomDate"
                anchors.centerIn: parent
                size: 17
                strong: true
                text: {
                    if (!page.view) return ""
                    if (page.span === 1) return page.back === 0 ? app.tr("loom_today") : app.date(page.view.from, "dddd, d MMMM")
                    return app.date(page.view.from, "d MMM") + " – " + app.date(page.view.until - 1, "d MMM")
                }
            }
            IconButton { objectName: "later"; anchors.right: parent.right; icon: "later"; enabled: page.back > 0; label: app.tr("loom_later"); onClicked: page.go(-1) }
        }
        Item {
            width: parent.width
            height: spans.y + spans.height
            Row {
                id: views
                anchors { left: parent.left; leftMargin: theme.dp(4) }
                spacing: theme.dp(18)
                Tab { objectName: "woven"; label: app.tr("loom_strip_label"); checked: !page.contrasted; onClicked: page.contrasted = false }
                Tab { objectName: "contrast"; label: app.tr("loom_contrast"); checked: page.contrasted; onClicked: page.contrasted = true }
            }
            Row {
                id: spans
                // On the same line, unless a language's words are too long for that.
                y: views.width + width + theme.dp(28) > parent.width ? views.height : 0
                anchors { right: parent.right; rightMargin: theme.dp(4) }
                spacing: theme.dp(18)
                Tab { objectName: "span1"; label: app.tr("loom_day"); checked: page.span === 1; onClicked: page.span = 1 }
                Tab { objectName: "span7"; label: app.tr("loom_week"); checked: page.span === 7; onClicked: page.span = 7 }
                Tab { objectName: "span30"; label: app.tr("loom_month"); checked: page.span === 30; onClicked: page.span = 30 }
            }
        }
    }

    Words {
        objectName: "loomEmpty"
        anchors { centerIn: parent }
        width: parent.width - theme.dp(64)
        visible: page.view !== null && page.view.woven.flowed === 0
        horizontalAlignment: Text.AlignHCenter
        dim: true
        text: app.tr("loom_empty")
    }

    // Woven.
    Press {
        id: woven
        objectName: "loom"
        function reveal() { curtain.restart() }
        visible: !page.contrasted && page.view !== null && page.view.woven.flowed > 0
        anchors { top: head.bottom; topMargin: theme.dp(8); bottom: totals.top; bottomMargin: theme.dp(8); horizontalCenter: parent.horizontalCenter }
        width: Math.min(parent.width, theme.dp(620))
        opacity: 1
        label: page.view ? app.session.spoken(page.view.woven, page.view.sources) + (page.stream ? " " + app.tr("loom_selected", [app.tr("loom_stream_action", [app.topicName(page.stream.topic), page.stream.flowed, page.stream.read])]) : "") : ""
        onClicked: page.next(1)
        Keys.onRightPressed: page.next(1)
        Keys.onLeftPressed: page.next(-1)
        Item {
            id: cloth
            width: parent.width
            clip: true
            height: parent.height
            NumberAnimation { id: curtain; target: cloth; property: "height"; from: 0; to: woven.height; duration: 900; easing.type: Easing.InOutCubic; onStopped: cloth.height = Qt.binding(function () { return woven.height }) }
            LoomCanvas { id: drawn; width: woven.width; height: woven.height; loom: page.view ? page.view.woven : null; chosen: page.chosen }
        }
        MouseArea { anchors.fill: parent; onClicked: { var t = app.session.topicAt(page.view.woven, mouse.x * 420 / width, mouse.y * 880 / height); page.chosen = t === page.chosen ? "" : t } }
        // Placed by hand and not by anchors, so that a right-to-left language does not move them off the drawing.
        Column {
            x: theme.dp(24); y: parent.height * 0.44
            Text { text: page.view ? app.session.compact(page.view.woven.flowed) : ""; color: theme.ink; font { family: theme.headline; pixelSize: theme.dp(44) } }
            Words { text: app.tr("loom_flowed_label"); dim: true; size: 14 }
        }
        Column {
            x: parent.width - width - theme.dp(24); y: parent.height * 0.6
            Text { anchors.right: parent.right; text: page.view ? app.session.compact(page.view.woven.read) : ""; color: theme.ink; font { family: theme.headline; pixelSize: theme.dp(44) } }
            Words { anchors.right: parent.right; text: app.tr("loom_read_label"); dim: true; size: 14 }
        }
    }
    Item {
        id: totals
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: theme.dp(52)
        visible: woven.visible
        Row {
            anchors.centerIn: parent
            spacing: theme.dp(8)
            Rectangle { visible: page.stream !== null; anchors.verticalCenter: parent.verticalCenter; width: theme.dp(11); height: width; radius: width / 2; color: page.stream ? theme.topicColor(page.stream.topic) : "transparent"; border { width: 1; color: theme.inkDim } }
            Words {
                objectName: "loomTotals"
                size: 15
                dim: !page.stream
                text: !page.view ? "" : page.stream ? app.tr("loom_stream_action", [app.topicName(page.stream.topic), page.stream.flowed, page.stream.read])
                    : app.tr("loom_inspector_read", [page.view.woven.flowed, page.view.woven.read]) + " · " + app.tr(page.view.sources === 1 ? "loom_source_one" : "loom_source_many", [page.view.sources])
            }
        }
    }

    // In contrast.
    Flickable {
        objectName: "contrastView"
        anchors { top: head.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        visible: page.contrasted && page.view !== null && page.view.woven.flowed > 0
        contentHeight: sheet.height + theme.dp(64)
        clip: true
        ScrollBar.vertical: ScrollBar { }
        Contrast { id: sheet; x: Math.round((parent.width - width) / 2); y: theme.dp(20); width: Math.min(parent.width - theme.dp(32), theme.dp(640)); view: page.view; order: page.order; onOrderChosen: page.order = order }
    }
}
