import QtQuick 2.12

/**
 * What flowed against what was read, laid bare: how much of it reached the reader,
 * then each topic's share of the one beside its share of the other, then where in
 * the world the reading came from. Every bar and dot has its number beside it.
 */
Column {
    id: sheet
    property var view: null
    property string order: "flowed"
    signal orderChosen(string order)
    readonly property var contrast: view ? view.contrast : null
    readonly property int silent: view ? Math.max(0, view.sources - view.delivered) : 0
    spacing: theme.dp(36)

    Column {
        width: parent.width
        spacing: theme.dp(12)
        Words { text: app.tr("contrast_reach"); strong: true; size: 17; Accessible.role: Accessible.Heading }
        Rectangle {
            width: parent.width
            height: theme.dp(14)
            color: theme.line
            Rectangle { height: parent.height; width: sheet.contrast && sheet.contrast.flowed ? Math.max(sheet.contrast.read ? theme.dp(2) : 0, parent.width * sheet.contrast.read / sheet.contrast.flowed) : 0; color: theme.ink }
        }
        Words { objectName: "reach"; width: parent.width; size: 16; text: sheet.contrast ? app.tr("loom_inspector_read", [sheet.contrast.flowed, sheet.contrast.read]) : "" }
        Words {
            width: parent.width; size: 14; dim: true
            text: sheet.view ? app.tr(sheet.view.sources === 1 ? "loom_source_one" : "loom_source_many", [sheet.view.sources]) + (sheet.silent ? " · " + app.tr("contrast_silent", [sheet.silent]) : "") : ""
        }
    }

    Column {
        width: parent.width
        spacing: theme.dp(4)
        Item {
            width: parent.width
            height: theme.dp(44)
            Words { anchors { left: parent.left; verticalCenter: parent.verticalCenter } text: app.tr("contrast_by_topic"); strong: true; size: 17; Accessible.role: Accessible.Heading }
            Row {
                anchors.right: parent.right
                spacing: theme.dp(16)
                Tab { objectName: "byFlowed"; label: app.tr("contrast_flowed"); checked: sheet.order === "flowed"; onClicked: sheet.orderChosen("flowed") }
                Tab { objectName: "byRead"; label: app.tr("contrast_read"); checked: sheet.order === "read"; onClicked: sheet.orderChosen("read") }
                Tab { objectName: "byGap"; label: app.tr("contrast_gap"); checked: sheet.order === "gap"; onClicked: sheet.orderChosen("gap") }
            }
        }
        Words {
            readonly property var gap: sheet.contrast ? sheet.contrast.widest : null
            width: parent.width; size: 14; dim: true; bottomPadding: theme.dp(6)
            visible: gap !== null
            text: gap ? app.tr("contrast_widest_gap", [app.topicName(gap.topic), gap.flowedShare, gap.readShare]) : ""
        }
        Repeater {
            objectName: "contrastRows"
            model: sheet.contrast ? sheet.contrast.rows : []
            Item {
                id: row
                readonly property color ink: theme.topicColor(modelData.topic)
                width: sheet.width
                height: theme.dp(50)
                Accessible.role: Accessible.StaticText
                Accessible.name: app.tr("loom_stream_action", [app.topicName(modelData.topic), modelData.flowed, modelData.read])
                Words { text: app.topicName(modelData.topic); size: 16; Accessible.ignored: true }
                Words { anchors.right: parent.right; text: app.tr("contrast_share_pair", [modelData.flowedShare, modelData.readShare]); size: 13; dim: true; Accessible.ignored: true }
                Item {
                    id: scale
                    LayoutMirroring.enabled: false
                    x: theme.dp(6); y: theme.dp(26)
                    width: parent.width - theme.dp(12); height: theme.dp(14)
                    readonly property real flowedAt: width * modelData.flowedShare / sheet.contrast.most
                    readonly property real readAt: width * modelData.readShare / sheet.contrast.most
                    Rectangle { anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter } height: 1; color: theme.line }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; x: Math.min(scale.flowedAt, scale.readAt); width: Math.abs(scale.flowedAt - scale.readAt); height: theme.dp(3); color: row.ink }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; x: scale.flowedAt - width / 2; width: theme.dp(12); height: width; radius: width / 2; color: theme.field; border { width: theme.dp(2); color: theme.ink } }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; x: scale.readAt - width / 2; width: theme.dp(10); height: width; radius: width / 2; color: theme.ink }
                }
            }
        }
        Row {
            spacing: theme.dp(16)
            Row { spacing: theme.dp(6); Rectangle { anchors.verticalCenter: parent.verticalCenter; width: theme.dp(11); height: width; radius: width / 2; color: "transparent"; border { width: theme.dp(2); color: theme.ink } } Words { size: 13; dim: true; text: app.tr("contrast_flowed") } }
            Row { spacing: theme.dp(6); Rectangle { anchors.verticalCenter: parent.verticalCenter; width: theme.dp(10); height: width; radius: width / 2; color: theme.ink } Words { size: 13; dim: true; text: app.tr("contrast_read") } }
        }
    }

    Column {
        width: parent.width
        spacing: theme.dp(10)
        visible: sheet.view !== null && sheet.view.regions.length > 0
        Words { width: parent.width; text: app.tr("loom_where_reading"); strong: true; size: 17; Accessible.role: Accessible.Heading }
        Repeater {
            model: sheet.view ? sheet.view.regions : []
            Column {
                width: sheet.width
                spacing: theme.dp(5)
                Words { width: parent.width; size: 15; text: app.tr("loom_topic_count", [app.regionName(modelData.region), modelData.read]) }
                Rectangle { height: theme.dp(4); width: Math.max(theme.dp(4), parent.width * modelData.read / sheet.view.regions[0].read); color: theme.ink }
            }
        }
    }
}
