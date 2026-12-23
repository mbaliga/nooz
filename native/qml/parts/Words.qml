import QtQuick 2.12

/** Text in the app's own voice. Plain by construction: a feed cannot bring markup in. */
Text {
    property bool dim: false
    property bool strong: false
    property real size: 15
    textFormat: Text.PlainText
    wrapMode: Text.Wrap
    color: dim ? theme.inkDim : theme.ink
    linkColor: color
    font.family: theme.sans
    font.weight: strong ? Font.Bold : Font.Normal
    font.pixelSize: theme.dp(size)
}
