import QtQuick 2.12
import QtQuick.Controls 2.12

/** A page's own note, from the bottom of it: closed by a press outside, by Back, or by its button. */
FocusScope {
    id: sheet
    property bool open: false
    property string title: ""
    default property alias content: column.data
    signal closed()
    function show() { open = true; body.contentY = 0; forceActiveFocus() }
    function close() { if (!open) return; open = false; closed() }
    visible: open
    z: 5

    Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.35 }
    MouseArea { anchors.fill: parent; onClicked: sheet.close(); onWheel: wheel.accepted = true }
    Rectangle {
        id: card
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        width: Math.min(parent.width, theme.dp(560))
        height: Math.min(parent.height * 0.7, column.height + theme.dp(48))
        color: theme.field
        Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: Math.max(1, theme.dp(1.5)); color: theme.ink }
        MouseArea { anchors.fill: parent }
        Flickable {
            id: body
            anchors { fill: parent; topMargin: theme.dp(2) }
            contentHeight: column.height + theme.dp(46)
            clip: true
            ScrollBar.vertical: ScrollBar { }
            Column {
                id: column
                x: theme.dp(24)
                y: theme.dp(22)
                width: body.width - theme.dp(48)
                spacing: theme.dp(10)
                Text {
                    width: parent.width - theme.dp(44)
                    visible: text !== ""
                    text: sheet.title
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: theme.ink
                    font { family: theme.headline; pixelSize: theme.dp(26) }
                    Accessible.role: Accessible.Heading
                    Accessible.name: text
                }
            }
        }
        IconButton { objectName: "closeSheet"; anchors { right: parent.right; top: parent.top; margins: theme.dp(8) } icon: "close"; label: app.tr("defuse_close"); onClicked: sheet.close() }
    }
}
