import QtQuick 2.12
import QtQuick.Controls 2.12

/**
 * The Stand as a newspaper sets it. One column on a phone, two or three where there
 * is room. What goes where is front.mjs's to say; it is made anew when a fetch has
 * ended, never under the reader's eyes, and it ends.
 */
Flickable {
    id: page
    property var front: null            // { lead, seconds, sections, shown, total }
    property var flow: []
    property int sourceCount: 0
    property var history: []
    property string historyError: ""
    signal topicChosen(string topic)
    signal allChosen()
    signal retryHistory()

    readonly property real side: theme.dp(width >= theme.dp(700) ? 32 : 16)
    readonly property real inner: Math.min(width - side * 2, theme.dp(1120))
    readonly property int columns: inner >= theme.dp(900) ? 3 : inner >= theme.dp(600) ? 2 : 1
    readonly property real gutter: theme.dp(32)
    readonly property real one: (inner - gutter * (columns - 1)) / columns

    contentHeight: paper.height + theme.dp(40)
    clip: true
    flickableDirection: Flickable.VerticalFlick
    ScrollBar.vertical: ScrollBar { }
    function by(amount) { contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), contentY + amount)) }
    Keys.onSpacePressed: by((event.modifiers & Qt.ShiftModifier ? -0.9 : 0.9) * height)
    Keys.onPressed: {
        if (event.key === Qt.Key_Down) by(theme.dp(60))
        else if (event.key === Qt.Key_Up) by(-theme.dp(60))
        else if (event.key === Qt.Key_PageDown) by(0.9 * height)
        else if (event.key === Qt.Key_PageUp) by(-0.9 * height)
        else if (event.key === Qt.Key_Home) contentY = 0
        else if (event.key === Qt.Key_End) by(contentHeight)
        else return
        event.accepted = true
    }
    property bool pulled: false
    onContentYChanged: if (dragging) pulled = verticalOvershoot < -theme.dp(72)
    onDragEnded: if (pulled) { pulled = false; app.session.refresh() }

    Column {
        id: paper
        x: Math.round((page.width - page.inner) / 2)
        width: page.inner

        Item {
            width: parent.width
            height: theme.dp(34)
            Words { anchors { left: parent.left; verticalCenter: parent.verticalCenter } size: 13; dim: true; text: app.date(app.session.now(), "dddd, d MMMM") }
            Words { anchors { right: parent.right; verticalCenter: parent.verticalCenter } size: 13; dim: true; text: app.tr(page.sourceCount === 1 ? "loom_source_one" : "loom_source_many", [page.sourceCount]) }
        }
        Rectangle { width: parent.width; height: Math.max(1, theme.dp(1.5)); color: theme.ink }
        Item { width: 1; height: theme.dp(2) }
        Rectangle { width: parent.width; height: 1; color: theme.ink }
        FlowBar { objectName: "dayBar"; width: parent.width; inset: 0; flow: page.flow; visible: page.flow.length > 0; onClicked: app.openLoom() }
        Status { width: parent.width }

        // The lead, with the next stories and the almanac beside it where there is room.
        Item {
            width: parent.width
            height: page.columns === 3 ? Math.max(lead.height + almanac.height, beside.height) : lead.height + beside.height + almanac.height
            FrontStory {
                id: lead
                objectName: "lead"
                width: page.columns === 3 && beside.any ? page.one * 2 + page.gutter : page.inner
                item: page.front ? page.front.lead : null
                visible: page.front !== null
                pictured: true
                deck: 4
                size: page.columns === 3 ? 42 : page.columns === 2 ? 38 : 31
            }
            Rectangle { visible: page.columns === 3 && beside.any; x: page.one * 2 + page.gutter * 1.5; y: theme.dp(12); width: 1; height: parent.height - theme.dp(24); color: theme.line }
            Column {
                id: beside
                readonly property bool any: page.front !== null && page.front.seconds.length > 0
                x: page.columns === 3 ? page.one * 2 + page.gutter * 2 : 0
                y: page.columns === 3 ? 0 : lead.height
                width: page.columns === 3 ? page.one : page.inner
                Flow {
                    id: seconds
                    readonly property bool paired: page.columns === 2
                    width: parent.width
                    spacing: paired ? page.gutter : 0
                    Repeater {
                        model: page.front ? page.front.seconds : []
                        Column {
                            width: seconds.paired ? page.one : seconds.width
                            Rectangle { width: parent.width; height: 1; color: theme.line; visible: page.columns !== 3 || index > 0 }
                            FrontStory { objectName: "second" + index; item: modelData; size: 23; deck: 2 }
                        }
                    }
                }
            }
            HistoryColumn {
                id: almanac
                objectName: "history"
                y: page.columns === 3 ? lead.height : lead.height + beside.height
                width: page.columns === 3 ? lead.width : page.inner
                height: visible ? implicitHeight : 0
                topPadding: theme.dp(12)
                events: page.history
                error: page.historyError
                onRetry: page.retryHistory()
            }
        }

        Row {
            id: topics
            width: parent.width
            topPadding: theme.dp(14)
            spacing: page.gutter
            Repeater {
                model: page.front ? app.session.inColumns(page.front.sections, page.columns) : []
                Column {
                    width: page.one
                    spacing: theme.dp(18)
                    Repeater {
                        model: modelData
                        Column {
                            width: page.one
                            SectionRule { objectName: "section_" + modelData.topic; width: parent.width; title: app.topicName(modelData.topic); more: String(modelData.total); onClicked: page.topicChosen(modelData.topic) }
                            Repeater {
                                model: modelData.stories
                                Column {
                                    width: page.one
                                    Rectangle { width: parent.width; height: 1; color: theme.line; visible: index > 0 }
                                    FrontStory { item: modelData; size: 19 }
                                }
                            }
                        }
                    }
                }
            }
        }

        // The end of the page, and the way to everything there is.
        Column {
            width: parent.width
            topPadding: theme.dp(28)
            spacing: theme.dp(12)
            visible: page.front !== null
            Words { objectName: "frontEnd"; width: parent.width; horizontalAlignment: Text.AlignHCenter; dim: true; size: 13; text: page.front ? app.tr("front_end", [page.front.shown, page.front.total]) : "" }
            TextButton { objectName: "allStories"; anchors.horizontalCenter: parent.horizontalCenter; label: app.tr("front_all"); onClicked: page.allChosen() }
        }
    }
}
