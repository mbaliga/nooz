import QtQuick 2.12

/** The head of a section on the front page: a rule, its name, and, where there is more, the way to all of it. */
Press {
    id: head
    property string title: ""
    property string more: ""
    label: title + (more !== "" ? ", " + more : "")
    enabled: more !== ""
    opacity: down ? 0.6 : 1
    implicitHeight: theme.dp(44)
    Accessible.role: Accessible.Heading
    Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: theme.dp(6) } height: Math.max(1, theme.dp(1.5)); color: theme.ink }
    Words { anchors { left: parent.left; right: count.left; verticalCenter: parent.verticalCenter; verticalCenterOffset: theme.dp(5) } text: head.title; size: 14; strong: true; wrapMode: Text.NoWrap; elide: Text.ElideRight; Accessible.ignored: true }
    Words { id: count; anchors { right: parent.right; verticalCenter: parent.verticalCenter; verticalCenterOffset: theme.dp(5) } text: head.more; size: 13; dim: true; wrapMode: Text.NoWrap; Accessible.ignored: true }
}
