import QtQuick 2.12

/** A button that says what it does. `filled` for the one the screen is about. */
Press {
    id: button
    property bool filled: false
    implicitWidth: words.implicitWidth + theme.dp(32)
    implicitHeight: Math.max(theme.dp(44), words.implicitHeight + theme.dp(20))
    Rectangle {
        anchors.fill: parent
        radius: theme.dp(2)
        color: button.filled ? theme.ink : "transparent"
        border { width: button.filled ? 0 : 1; color: theme.ink }
    }
    Words {
        id: words
        anchors.centerIn: parent
        width: Math.min(implicitWidth, button.width - theme.dp(16))
        horizontalAlignment: Text.AlignHCenter
        text: button.label
        color: button.filled ? theme.field : theme.ink
        Accessible.ignored: true
    }
}
