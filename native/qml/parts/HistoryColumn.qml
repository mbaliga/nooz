import QtQuick 2.12

/** Today in History: dated lines beside the news, with no claim that the two are connected. */
Column {
    id: column
    property var events: []
    property string error: ""
    signal retry()
    visible: events.length > 0 || error !== ""
    spacing: theme.dp(4)
    SectionRule { width: parent.width; title: app.tr("settings_today_in_history") }
    Repeater {
        model: column.events
        Press {
            readonly property bool leads: modelData.url !== ""
            width: column.width
            implicitHeight: Math.max(theme.dp(44), line.height + theme.dp(14))
            enabled: leads
            opacity: 1
            label: modelData.year + ". " + modelData.text + (leads ? " " + app.tr("history_read_year", [modelData.year]) : "")
            onClicked: app.openLink(modelData.url)
            Text { id: year; y: theme.dp(7); width: theme.dp(48); text: modelData.year; color: theme.ink; font { family: theme.headline; pixelSize: theme.dp(16) } }
            Words { id: line; anchors { left: year.right; right: parent.right; top: parent.top; topMargin: theme.dp(8) } text: modelData.text; size: 14; lineHeight: 1.15; Accessible.ignored: true }
        }
    }
    Press {
        visible: column.error !== ""
        width: parent.width
        implicitHeight: Math.max(theme.dp(44), sorry.height + theme.dp(16))
        label: app.tr("history_try_again")
        onClicked: column.retry()
        Words { id: sorry; anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter } dim: true; size: 14; text: column.error ? app.tr("history_retry_notice", [app.tr("history_no_answer")]) : ""; Accessible.ignored: true }
    }
    Press {
        visible: column.events.length > 0
        width: parent.width
        label: app.tr("history_open_wikipedia")
        onClicked: app.openLink(app.session.historyPage)
        Words { anchors.verticalCenter: parent.verticalCenter; dim: true; size: 12; text: app.session.historyCredit; Accessible.ignored: true }
    }
}
