import QtQuick 2.12

/** A story in a list: who, when, about what, the headline, and the start of it. */
Press {
    id: row
    property string headline: ""
    property string source: ""
    property string topic: "general"
    property string summary: ""
    property string image: ""
    property real published: 0
    property bool read: false
    property bool saved: false
    property bool current: false
    label: app.tr(read ? "row_read_a11y" : "row_a11y", [headline, source, app.when(published)])

    implicitHeight: Math.max(words.height, picture.visible ? picture.height : 0) + theme.dp(28)

    Rectangle { anchors.fill: parent; color: row.current ? theme.raised : "transparent" }
    Column {
        id: words
        anchors { left: parent.left; right: picture.visible ? picture.left : parent.right; leftMargin: theme.dp(16); rightMargin: theme.dp(16); top: parent.top; topMargin: theme.dp(14) }
        spacing: theme.dp(5)
        Row {
            width: parent.width
            spacing: theme.dp(6)
            Rectangle { id: dot; width: theme.dp(9); height: width; radius: width / 2; color: theme.topicColor(row.topic); border { width: 1; color: theme.inkDim } anchors.verticalCenter: parent.verticalCenter }
            Words {
                width: Math.min(implicitWidth, parent.width - dot.width - time.width - mark.width - parent.spacing * 3)
                text: row.source; size: 12; dim: true; wrapMode: Text.NoWrap; elide: Text.ElideRight
            }
            Words { id: time; text: "· " + app.when(row.published) + " · " + app.topicName(row.topic); size: 12; dim: true; wrapMode: Text.NoWrap }
            Icon { id: mark; name: row.saved ? "savedOn" : ""; size: 14; visible: row.saved; width: visible ? theme.dp(14) : 0 }
        }
        Words { objectName: "headline"; width: parent.width; text: row.headline; font.family: theme.headline; dim: row.read; size: 19; lineHeight: 0.9; bottomPadding: theme.dp(2); maximumLineCount: 4; elide: Text.ElideRight }
        Words { width: parent.width; visible: text !== "" && !row.read; text: row.summary; dim: true; size: 14; maximumLineCount: 2; elide: Text.ElideRight }
    }
    Image {
        id: picture
        // Offline means no request at all, pictures included.
        readonly property bool wanted: row.image !== "" && app.session.pref("images", true) && !app.session.offline
        visible: wanted && status !== Image.Error
        anchors { right: parent.right; rightMargin: theme.dp(16); top: parent.top; topMargin: theme.dp(16) }
        width: theme.dp(76); height: theme.dp(76)
        source: wanted ? row.image : ""
        sourceSize: Qt.size(theme.dp(152), 0)
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        clip: true
        opacity: row.read ? 0.6 : 1
    }
    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: theme.dp(16); rightMargin: theme.dp(16) } height: 1; color: theme.line }
}
