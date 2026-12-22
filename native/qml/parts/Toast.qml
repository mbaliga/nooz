import QtQuick 2.12

/** A line that says what just happened, and goes. */
Rectangle {
    id: toast
    function show(words) { text.text = words; opacity = 1; timer.restart() }
    readonly property string words: text.text
    width: Math.min(text.implicitWidth, app.width - theme.dp(80)) + theme.dp(32)
    height: text.height + theme.dp(20)
    radius: theme.dp(4)
    color: theme.ink
    opacity: 0
    visible: opacity > 0
    z: 99
    Behavior on opacity { NumberAnimation { duration: 150 } }
    Words { id: text; objectName: "toastWords"; anchors.centerIn: parent; width: Math.min(implicitWidth, app.width - theme.dp(80)); color: theme.field; Accessible.role: Accessible.AlertMessage; Accessible.name: text }
    Timer { id: timer; interval: 4000; onTriggered: toast.opacity = 0 }
}
