import QtQuick 2.12

/** One line of typing, with its hint and a way to clear it. */
FocusScope {
    id: field
    property alias text: input.text
    property alias inputMethodHints: input.inputMethodHints
    property string label: ""
    signal accepted()
    implicitHeight: theme.dp(44)
    implicitWidth: theme.dp(240)

    Rectangle { anchors.fill: parent; radius: theme.dp(2); color: theme.raised; border { width: input.activeFocus ? theme.dp(2) : 1; color: input.activeFocus ? theme.focus : theme.line } }
    TextInput {
        id: input
        anchors { fill: parent; leftMargin: theme.dp(12); rightMargin: clear.visible ? clear.width : theme.dp(12) }
        verticalAlignment: TextInput.AlignVCenter
        color: theme.ink
        selectionColor: theme.focus
        font { family: theme.sans; pixelSize: theme.dp(16) }
        clip: true
        focus: true
        activeFocusOnTab: true
        selectByMouse: true
        Accessible.role: Accessible.EditableText
        Accessible.name: field.label
        onAccepted: field.accepted()
    }
    Words {
        anchors { fill: input }
        verticalAlignment: Text.AlignVCenter
        dim: true
        elide: Text.ElideRight
        wrapMode: Text.NoWrap
        visible: input.text === "" && input.preeditText === ""
        text: field.label
        Accessible.ignored: true
    }
    IconButton { id: clear; visible: input.text !== ""; anchors.right: parent.right; icon: "close"; label: app.tr("list_clear"); onClicked: { input.text = ""; input.forceActiveFocus() } }
}
