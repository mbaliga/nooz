import QtQuick 2.12
import QtQuick.Controls 2.12
import "../parts"

// What flowed from the reader's sources against what they read of it, topic by
// topic. Two bars to one scale and both numbers: nothing is told by colour alone.
FocusScope {
    id: page
    readonly property bool isArticle: false
    property int days: 7
    property var flow: []
    readonly property int flowed: flow.reduce(function (n, t) { return n + t.flowed }, 0)
    readonly property int opened: flow.reduce(function (n, t) { return n + t.opened }, 0)
    readonly property int most: flow.length ? flow[0].flowed : 1

    function load() {
        var end = app.session.today() + 86400000
        flow = app.session.flow(end - days * 86400000, end)
    }
    Component.onCompleted: load()
    onDaysChanged: load()
    Connections { target: app.session; onChanged: page.load() }

    Rectangle { anchors.fill: parent; color: theme.field }
    Header { id: header; title: app.tr("screen_loom") }
    Flickable {
        anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        contentHeight: column.height + theme.dp(48)
        clip: true
        focus: true
        ScrollBar.vertical: ScrollBar { }
        Column {
            id: column
            x: theme.dp(20)
            y: theme.dp(16)
            width: Math.min(parent.width - theme.dp(40), theme.dp(640))
            spacing: theme.dp(16)
            Words { width: parent.width; dim: true; text: app.tr("loom_subtitle") }
            Row {
                spacing: theme.dp(6)
                Chip { label: app.tr("loom_today"); checked: page.days === 1; onClicked: page.days = 1 }
                Chip { label: app.tr("loom_week"); checked: page.days === 7; onClicked: page.days = 7 }
            }
            Words { objectName: "loomTotals"; width: parent.width; strong: true; size: 20; text: page.flowed ? app.tr("loom_inspector_read", [page.flowed, page.opened]) : app.tr("loom_nothing_to_weave") }
            Repeater {
                model: page.flow
                Column {
                    width: column.width
                    spacing: theme.dp(4)
                    Words { width: parent.width; size: 14; text: app.tr("loom_stream_action", [app.topicName(modelData.topic), modelData.flowed, modelData.opened]) }
                    Rectangle { width: Math.max(1, parent.width * modelData.flowed / page.most); height: theme.dp(12); color: theme.topicColor(modelData.topic); border { width: 1; color: theme.line } }
                    Rectangle { width: parent.width * modelData.opened / page.most; height: theme.dp(5); color: theme.ink }
                }
            }
            Words { width: parent.width; visible: page.flowed > 0; dim: true; size: 13; text: app.tr("loom_key") }
        }
    }
}
