import QtQuick 2.12

/** Something to press: by finger, mouse, keyboard or a screen reader. At least 44dp each way. */
Item {
    id: press
    property string label: ""
    property bool checkable: false
    property bool checked: false
    readonly property bool down: area.pressed
    signal clicked()

    implicitWidth: theme.dp(44)
    implicitHeight: theme.dp(44)
    activeFocusOnTab: true
    opacity: !enabled ? 0.4 : (down ? 0.6 : 1)

    Accessible.role: checkable ? Accessible.CheckBox : Accessible.Button
    Accessible.name: label
    Accessible.checkable: checkable
    Accessible.checked: checked
    Accessible.focusable: true
    Accessible.onPressAction: press.clicked()
    Accessible.onToggleAction: press.clicked()
    Keys.onReturnPressed: press.clicked()
    Keys.onEnterPressed: press.clicked()
    Keys.onSpacePressed: press.clicked()

    MouseArea { id: area; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: press.clicked() }
    Rectangle { anchors.fill: parent; color: "transparent"; radius: theme.dp(4); border { width: theme.dp(2); color: theme.focus } visible: press.activeFocus && keyed.on; z: 9 }
    // A ring for the keyboard only: a finger does not need one.
    QtObject { id: keyed; property bool on: false }
    onActiveFocusChanged: keyed.on = activeFocus && !area.pressed
}
