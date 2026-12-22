import QtQuick 2.12

/** Theme, face and size: the same controls over an article and in Settings. */
Rectangle {
    id: panel
    property bool framed: true
    color: framed ? theme.raised : "transparent"
    height: rows.height + (framed ? theme.dp(24) : 0)
    // Presses on the panel are not presses on the story under it.
    MouseArea { anchors.fill: parent; enabled: panel.framed }
    Column {
        id: rows
        x: panel.framed ? theme.dp(16) : 0
        y: panel.framed ? theme.dp(12) : 0
        width: panel.width - x * 2
        spacing: theme.dp(8)
        Words { text: app.tr("settings_theme"); dim: true; size: 13 }
        Flow {
            width: parent.width
            spacing: theme.dp(6)
            Repeater {
                model: [["system", app.tr("theme_system")], ["white", app.tr("theme_white")], ["paper", app.tr("theme_paper")], ["dark", app.tr("theme_dark")]]
                Chip { objectName: "theme_" + modelData[0]; label: modelData[1]; checked: theme.mode === modelData[0]; onClicked: app.session.setPref("theme", modelData[0]) }
            }
        }
        Words { text: app.tr("settings_font"); dim: true; size: 13 }
        Flow {
            width: parent.width
            spacing: theme.dp(6)
            Repeater {
                // The faces' own names, which are the same in every language.
                model: [["grotesk", "Hyle Grotesk"], ["serif", "PT Serif"], ["print", "Hyle Print"]]
                Chip { label: modelData[1]; checked: theme.font === modelData[0]; onClicked: app.session.setPref("font", modelData[0]) }
            }
        }
        Words { text: app.tr("settings_text_size"); dim: true; size: 13 }
        Row {
            spacing: theme.dp(12)
            function step(by) { app.session.setPref("textScale", Math.max(0.8, Math.min(2.2, Math.round((theme.textScale + by) * 10) / 10))) }
            TextButton { objectName: "smaller"; label: "A−"; Accessible.name: app.tr("text_smaller"); enabled: theme.textScale > 0.8; onClicked: parent.step(-0.1) }
            Words { height: parent.height; verticalAlignment: Text.AlignVCenter; text: app.tr("reading_font_size_value", [Math.round(theme.textScale * 100)]) }
            TextButton { objectName: "larger"; label: "A+"; Accessible.name: app.tr("text_larger"); enabled: theme.textScale < 2.2; onClicked: parent.step(0.1) }
        }
    }
    Rectangle { visible: panel.framed; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: theme.line }
}
