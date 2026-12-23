import QtQuick 2.12

/** A setting that is on or off, with its explanation. The knob's place says which, not its colour. */
Press {
    id: control
    property string body: ""
    checkable: true
    width: parent ? parent.width : 0
    implicitHeight: Math.max(theme.dp(48), words.height + theme.dp(16))
    Column {
        id: words
        anchors { left: parent.left; right: track.left; rightMargin: theme.dp(16); verticalCenter: parent.verticalCenter }
        spacing: theme.dp(2)
        Words { width: parent.width; text: control.label; size: 16; Accessible.ignored: true }
        Words { width: parent.width; visible: text !== ""; text: control.body; dim: true; size: 13 }
    }
    Rectangle {
        id: track
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: theme.dp(44); height: theme.dp(24); radius: height / 2
        color: control.checked ? theme.ink : "transparent"
        border { width: theme.dp(1.5); color: control.checked ? theme.ink : theme.inkDim }
        Rectangle {
            width: theme.dp(16); height: width; radius: width / 2
            y: theme.dp(4)
            x: (control.checked !== app.rtl) ? parent.width - width - theme.dp(4) : theme.dp(4)
            color: control.checked ? theme.field : theme.inkDim
        }
    }
}
