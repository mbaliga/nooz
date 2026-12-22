import QtQuick 2.12

/** One choice of several. The chosen one is filled and underlined, never told by colour alone. */
Press {
    id: chip
    property color swatch: "transparent"
    checkable: true
    implicitWidth: row.implicitWidth + theme.dp(24)
    Rectangle {
        anchors { fill: parent; topMargin: theme.dp(6); bottomMargin: theme.dp(6) }
        radius: height / 2
        color: chip.checked ? theme.ink : "transparent"
        border { width: 1; color: chip.checked ? theme.ink : theme.line }
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: theme.dp(6)
        Rectangle { visible: chip.swatch.a > 0; width: theme.dp(9); height: width; radius: width / 2; color: chip.swatch; border { width: 1; color: theme.inkDim } anchors.verticalCenter: parent.verticalCenter }
        Words { text: chip.label; size: 14; wrapMode: Text.NoWrap; color: chip.checked ? theme.field : theme.ink; Accessible.ignored: true }
    }
}
