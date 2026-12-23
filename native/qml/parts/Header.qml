import QtQuick 2.12

/** The top of every page but the first: back, its name, and what can be done here. */
Rectangle {
    id: header
    property string title: ""
    default property alias actions: actionRow.data
    anchors { top: parent.top; left: parent.left; right: parent.right }
    height: theme.dp(56)
    color: theme.field
    z: 2
    IconButton { id: backButton; objectName: "back"; anchors { left: parent.left; leftMargin: theme.dp(4); verticalCenter: parent.verticalCenter } icon: "back"; label: app.tr("settings_back"); onClicked: app.back() }
    Words {
        anchors { left: backButton.right; right: actionRow.left; leftMargin: theme.dp(4); rightMargin: theme.dp(8); verticalCenter: parent.verticalCenter }
        text: header.title
        strong: true
        size: 18
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
        Accessible.role: Accessible.Heading
        Accessible.name: text
    }
    Row { id: actionRow; anchors { right: parent.right; rightMargin: theme.dp(4); verticalCenter: parent.verticalCenter } }
    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: theme.line }
}
