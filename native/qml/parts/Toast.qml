import QtQuick 2.12

/** A line that says what just happened, and goes. */
Rectangle {
    id: toast
    function show(what) { line.text = what; opacity = 1; timer.restart() }
    readonly property string words: line.text
    width: Math.min(line.implicitWidth, app.width - theme.dp(80)) + theme.dp(32)
    height: line.height + theme.dp(20)
    radius: theme.dp(4)
    color: theme.ink
    opacity: 0
    visible: opacity > 0
    z: 99
    Behavior on opacity { NumberAnimation { duration: 150 } }
    Words { id: line; objectName: "toastWords"; anchors.centerIn: parent; width: Math.min(implicitWidth, app.width - theme.dp(80)); color: theme.field; Accessible.role: Accessible.AlertMessage; Accessible.name: text }
    Timer { id: timer; interval: 4000; onTriggered: toast.opacity = 0 }
}
