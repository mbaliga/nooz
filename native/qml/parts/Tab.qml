import QtQuick 2.12

/** One view of several: words with a line under the one that is on. */
Press {
    id: tab
    checkable: true
    implicitWidth: words.implicitWidth
    Words { id: words; anchors.verticalCenter: parent.verticalCenter; text: tab.label; size: 14; wrapMode: Text.NoWrap; dim: !tab.checked; strong: tab.checked; Accessible.ignored: true }
    Rectangle { anchors { left: words.left; right: words.right; top: words.bottom; topMargin: theme.dp(3) } height: theme.dp(2); color: theme.ink; visible: tab.checked }
}
