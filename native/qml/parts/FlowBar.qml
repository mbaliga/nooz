import QtQuick 2.12

/**
 * What flowed from the reader's sources today, by topic, over what they read of it.
 * Each read share sits under the topic's own stretch, so the gap is what was left.
 */
Press {
    id: bar
    property var flow: []
    property real inset: theme.dp(16)
    readonly property int flowed: flow.reduce(function (n, t) { return n + t.flowed }, 0)
    readonly property int opened: flow.reduce(function (n, t) { return n + t.opened }, 0)
    label: app.tr("loom_strip_open") + ". " + app.tr("flow_today", [flowed, opened])
    implicitHeight: theme.dp(58)
    Row {
        id: strip
        anchors { left: parent.left; right: parent.right; leftMargin: bar.inset; rightMargin: bar.inset; top: parent.top; topMargin: theme.dp(10) }
        height: theme.dp(16)
        spacing: 1
        Repeater {
            model: bar.flow
            Item {
                height: strip.height
                width: bar.flowed ? (strip.width - (bar.flow.length - 1)) * modelData.flowed / bar.flowed : 0
                Rectangle { width: parent.width; height: theme.dp(10); color: theme.topicColor(modelData.topic) }
                Rectangle { width: parent.width * modelData.opened / modelData.flowed; height: theme.dp(3); y: theme.dp(12); color: theme.ink }
            }
        }
    }
    Words { anchors { left: strip.left; right: strip.right; top: strip.bottom; topMargin: theme.dp(6) } size: 12; dim: true; text: app.tr("flow_today", [bar.flowed, bar.opened]); elide: Text.ElideRight; wrapMode: Text.NoWrap; Accessible.ignored: true }
}
