import QtQuick 2.12
import QtQuick.Controls 2.12
import "../parts"

// The words the lens marks: the shipped ones, each of which can be silenced, and the reader's own.
FocusScope {
    id: page
    readonly property bool isArticle: false
    readonly property var own: app.session.pref("lensOwn", [])
    readonly property var off: app.session.pref("lensOff", [])
    readonly property string typed: filter.text.trim().toLowerCase()
    function has(term) { return typed === "" || term.toLowerCase().indexOf(typed) >= 0 }
    function add() { if (word.text.trim() === "") return; app.session.addTerm(word.text); word.text = "" }

    Rectangle { anchors.fill: parent; color: theme.field }
    Header { id: header; title: app.tr("settings_word_list") }
    Flickable {
        objectName: "words"
        anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        contentHeight: column.height + theme.dp(64)
        clip: true
        focus: true
        ScrollBar.vertical: ScrollBar { }
        Column {
            id: column
            x: theme.dp(20)
            y: theme.dp(16)
            width: Math.min(parent.width - theme.dp(40), theme.dp(720))
            spacing: theme.dp(12)

            Words { text: app.tr("word_list_custom"); size: 16; strong: true }
            Row {
                width: parent.width
                spacing: theme.dp(8)
                Field { id: word; objectName: "ownWord"; width: parent.width - addButton.width - parent.spacing; label: app.tr("word_list_add_hint"); onAccepted: page.add() }
                TextButton { id: addButton; objectName: "addWord"; filled: true; label: app.tr("sources_add_button"); Accessible.name: app.tr("word_list_add"); onClicked: page.add() }
            }
            Flow {
                width: parent.width
                spacing: theme.dp(16)
                Repeater {
                    model: page.own.filter(page.has)
                    Press {
                        implicitWidth: mine.implicitWidth + cross.width + theme.dp(4)
                        label: app.tr("word_list_remove", [modelData])
                        onClicked: app.session.removeTerm(modelData)
                        Words { id: mine; anchors.verticalCenter: parent.verticalCenter; text: modelData; size: 16; wrapMode: Text.NoWrap; Accessible.ignored: true }
                        Icon { id: cross; anchors { left: mine.right; leftMargin: theme.dp(4); verticalCenter: parent.verticalCenter } name: "close"; size: 16; color: theme.inkDim }
                    }
                }
            }

            Item { width: 1; height: theme.dp(4) }
            Words { text: app.tr("word_list_default"); size: 16; strong: true }
            Words { width: parent.width; dim: true; size: 13; text: app.tr("word_list_hint") }
            Field { id: filter; objectName: "wordFilter"; width: parent.width; label: app.tr("word_list_search") }
            Repeater {
                model: app.session.lexicon
                Column {
                    width: column.width
                    visible: words.count > 0
                    Words { topPadding: theme.dp(8); text: app.tr("lens_" + modelData.key); size: 13; dim: true }
                    Flow {
                        width: parent.width
                        spacing: theme.dp(16)
                        Repeater {
                            id: words
                            model: modelData.terms.filter(page.has)
                            Press {
                                readonly property bool silent: page.off.indexOf(modelData) >= 0
                                objectName: "term_" + modelData
                                checkable: true
                                checked: !silent
                                implicitWidth: Math.max(theme.dp(28), term.implicitWidth)
                                label: modelData
                                onClicked: app.session.silence(modelData, !silent)
                                Words { id: term; anchors.verticalCenter: parent.verticalCenter; text: modelData; size: 16; wrapMode: Text.NoWrap; dim: parent.silent; font.strikeout: parent.silent; Accessible.ignored: true }
                            }
                        }
                    }
                }
            }
        }
    }
}
