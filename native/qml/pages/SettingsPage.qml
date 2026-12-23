import QtQuick 2.12
import QtQuick.Controls 2.12
import "../parts"

FocusScope {
    id: page
    readonly property bool isArticle: false
    Rectangle { anchors.fill: parent; color: theme.field }
    Header { id: header; title: app.tr("screen_settings") }
    Flickable {
        objectName: "settings"
        anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        contentHeight: column.height + theme.dp(64)
        clip: true
        focus: true
        ScrollBar.vertical: ScrollBar { }
        Column {
            id: column
            x: theme.dp(20)
            y: theme.dp(16)
            width: Math.min(parent.width - theme.dp(40), theme.dp(640))
            spacing: theme.dp(16)

            TypePanel { width: parent.width; framed: false }
            Text { width: parent.width; wrapMode: Text.Wrap; text: app.tr("reading_preview_text"); color: theme.ink; lineHeight: 1.45; font { family: theme.reading; pixelSize: Math.round(theme.dp(18) * theme.textScale) } }

            Toggle { label: app.tr("settings_show_feed_images"); checked: app.session.pref("images", true); onClicked: app.session.setPref("images", !checked) }
            Toggle { objectName: "offlineToggle"; label: app.tr("reading_offline"); body: app.tr("offline_body"); checked: app.session.offline; onClicked: app.session.setPref("offline", !checked) }

            Toggle { objectName: "lensToggle"; label: app.tr("settings_highlight_loaded"); body: app.tr("settings_highlight_loaded_body"); checked: app.session.lens; onClicked: app.session.setPref("lens", !checked) }
            TextButton { objectName: "wordList"; label: app.tr("settings_word_list"); onClicked: app.openWords() }
            Toggle {
                objectName: "historyToggle"
                label: app.tr("settings_today_in_history")
                body: app.tr("settings_today_in_history_body")
                checked: app.session.pref("todayInHistory", false)
                onClicked: { app.session.setPref("todayInHistory", !checked); app.session.askHistory() }
            }
            Words { text: app.tr("settings_dictionary"); size: 16 }
            Words { width: parent.width; dim: true; size: 13; text: app.tr("settings_dictionary_body") }
            Row {
                spacing: theme.dp(12)
                readonly property bool landing: app.session.wordsLanded >= 0
                TextButton {
                    objectName: "dictionary"
                    enabled: !parent.landing
                    label: parent.landing ? app.tr("settings_downloading_dictionary") : app.session.hasDictionary ? app.tr("settings_remove") : app.tr("settings_download")
                    onClicked: {
                        if (app.session.hasDictionary) app.session.removeDictionary()
                        else app.session.getDictionary(function (error) { app.say(error ? app.tr(error) : app.tr("settings_downloaded")) })
                    }
                }
                Words {
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    dim: true
                    size: 14
                    text: parent.landing && app.session.wordsLanded > 0 ? Math.round(app.session.wordsLanded * 100) + "%" : app.session.dictionary.name + (app.session.hasDictionary ? "" : " · " + app.session.dictionary.megabytes + " MB")
                }
            }

            Words { text: app.tr("keep_title"); size: 16 }
            Words { width: parent.width; dim: true; size: 13; text: app.tr("keep_body") }
            Flow {
                width: parent.width
                spacing: theme.dp(6)
                Repeater {
                    model: [0, 25, 100]
                    Chip { label: modelData ? app.tr("keep_newest", [modelData]) : app.tr("keep_none"); checked: app.session.pref("keepOffline", 0) === modelData; onClicked: { app.session.setPref("keepOffline", modelData); app.session.keepText() } }
                }
            }

            Words { text: app.tr("language_title"); size: 16 }
            Words { width: parent.width; dim: true; size: 13; text: app.tr("language_explainer") }
            Flow {
                width: parent.width
                spacing: theme.dp(6)
                Chip { label: app.tr("language_match"); checked: app.session.pref("language", "") === ""; onClicked: app.session.setPref("language", "") }
                Repeater {
                    model: app.session.locales
                    Chip { objectName: "lang_" + modelData.tag; label: modelData.endonym; checked: app.session.pref("language", "") === modelData.tag; onClicked: app.session.setPref("language", modelData.tag) }
                }
            }

            Words { text: app.tr("settings_about"); size: 16 }
            Words { width: parent.width; dim: true; size: 14; text: app.tr("settings_about_body") }
            Words { width: parent.width; dim: true; size: 14; text: app.tr("about_privacy") }
            Words { width: parent.width; dim: true; size: 14; visible: app.version !== ""; text: "Nooz " + app.version }
            Flow {
                width: parent.width
                spacing: theme.dp(8)
                TextButton { label: app.tr("settings_view_source"); onClicked: app.openLink("https://github.com/mbaliga/nooz") }
            }
        }
    }
}
