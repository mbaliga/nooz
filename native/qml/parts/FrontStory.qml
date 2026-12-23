import QtQuick 2.12

/** A story as the front page sets it: its picture, headline, first lines, and where and when it is from. */
Press {
    id: story
    property var item: null
    property real size: 19
    property bool pictured: false
    property int deck: 0                // lines of the summary
    property real tallest: theme.dp(420)
    readonly property bool read: !!item && item.read
    width: parent ? parent.width : 0
    label: item ? app.tr(read ? "row_read_a11y" : "row_a11y", [item.title, item.sourceTitle, app.when(item.publishedAt)]) : ""
    implicitHeight: words.height + theme.dp(20)
    onClicked: app.openFront(item.id)

    Column {
        id: words
        y: theme.dp(10)
        width: parent.width
        spacing: theme.dp(6)
        Image {
            // Offline means no request at all, pictures included.
            readonly property bool wanted: story.pictured && !!story.item && story.item.image !== "" && app.session.pref("images", true) && !app.session.offline
            visible: wanted && status !== Image.Error
            width: parent.width
            height: Math.min(story.tallest, Math.round(width * 0.6))
            source: wanted ? story.item.image : ""
            sourceSize: Qt.size(Math.min(1320, Math.round(width * 1.5)), 0)
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            clip: true
            opacity: story.read ? 0.6 : 1
            Rectangle { anchors.fill: parent; visible: parent.status === Image.Loading; color: theme.line; opacity: 0.5 }
        }
        Text {
            objectName: "headline"
            width: parent.width
            topPadding: story.pictured ? theme.dp(6) : 0
            bottomPadding: theme.dp(story.size * 0.16)
            text: story.item ? story.item.title : ""
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 6
            elide: Text.ElideRight
            // Hyle Print's own lines stand far apart, which suits a paragraph and not a headline.
            lineHeight: 0.86
            color: story.read ? theme.inkDim : theme.ink
            font { family: theme.headline; pixelSize: theme.dp(story.size) }
        }
        Words { width: parent.width; visible: story.deck > 0 && text !== ""; text: story.item ? story.item.summary : ""; size: 15; dim: story.read; maximumLineCount: Math.max(1, story.deck); elide: Text.ElideRight; lineHeight: 1.15 }
        Words { width: parent.width; text: story.item ? story.item.sourceTitle + " · " + app.when(story.item.publishedAt) : ""; size: 12; dim: true; wrapMode: Text.NoWrap; elide: Text.ElideRight }
    }
}
