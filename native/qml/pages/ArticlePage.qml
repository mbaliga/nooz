import QtQuick 2.12
import QtQuick.Controls 2.12
import "../parts"

// One story, whole: from this device when it is here, from its own page when it is not.
FocusScope {
    id: page
    readonly property bool isArticle: true
    property var story: null
    property var ids: []
    property var paragraphs: []
    property bool loading: true
    property bool saved: false
    readonly property int index: ids.indexOf(story.id)
    /** The lens's marks, paragraph by paragraph. None while the lens is off. */
    readonly property var marks: app.session.lens ? app.session.marks(paragraphs) : []
    readonly property var shown: loading ? [] : (paragraphs.length ? paragraphs : (story.summary ? [story.summary] : []))
    readonly property real side: Math.max(theme.dp(20), (width - theme.dp(660)) / 2)

    Component.onCompleted: {
        saved = app.session.isSaved(story.id)
        app.session.article(story, function (text) {
            // Answers that come after the reader has moved on have no page to land on.
            if (!page) return
            paragraphs = text
            loading = false
        })
    }
    function go(step) {
        var next = index + step
        if (index >= 0 && next >= 0 && next < ids.length) app.openStory(ids[next], ids)
    }
    function marksOf(index) { return marks.filter(function (m) { return m.paragraph === index }) }
    function closeSheet() { if (!note.open) return false; note.close(); view.forceActiveFocus(); return true }
    function ask(mark) { note.mark = mark; note.kind = "mark"; note.show() }
    function look(word) { note.word = word; note.found = app.session.define(word); note.kind = "word"; note.show() }
    function keep() { saved = !saved; app.session.setSaved(story.id, saved); app.say(app.tr(saved ? "saved_now" : "saved_gone")) }

    Rectangle { anchors.fill: parent; color: theme.field }
    Header {
        id: header
        IconButton { objectName: "save"; icon: page.saved ? "savedOn" : "saved"; checkable: true; checked: page.saved; label: app.tr("save_story"); onClicked: page.keep() }
        IconButton { objectName: "share"; visible: page.story.link !== ""; icon: "share"; label: app.tr("reader_share_item"); onClicked: app.shareLink(page.story.title, page.story.link) }
        IconButton { visible: page.story.link !== ""; icon: "out"; label: app.tr("reader_open_in_browser"); onClicked: app.openLink(page.story.link) }
        IconButton { objectName: "lens"; icon: app.session.lens ? "lensOn" : "lens"; checkable: true; checked: app.session.lens; label: app.tr("reader_lens_toggle"); onClicked: app.session.setPref("lens", !app.session.lens) }
        IconButton { icon: "type"; label: app.tr("reading_typography"); onClicked: type.visible = !type.visible }
    }

    TypePanel { id: type; visible: false; anchors { top: header.bottom; left: parent.left; right: parent.right } z: 3 }

    Flickable {
        id: view
        objectName: "article"
        anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        contentHeight: column.height + theme.dp(64)
        clip: true
        focus: true
        flickableDirection: Flickable.VerticalFlick
        ScrollBar.vertical: ScrollBar { }
        function by(amount) { contentY = Math.max(0, Math.min(contentHeight - height, contentY + amount)) }
        Keys.onSpacePressed: by((event.modifiers & Qt.ShiftModifier ? -0.9 : 0.9) * height)
        Keys.onPressed: {
            if (event.key === Qt.Key_Down) by(theme.dp(60))
            else if (event.key === Qt.Key_Up) by(-theme.dp(60))
            else if (event.key === Qt.Key_PageDown) by(0.9 * height)
            else if (event.key === Qt.Key_PageUp) by(-0.9 * height)
            else if (event.key === Qt.Key_Home) contentY = 0
            else if (event.key === Qt.Key_End) by(contentHeight)
            else return
            event.accepted = true
        }

        Column {
            id: column
            x: page.side
            y: theme.dp(20)
            width: view.width - page.side * 2
            spacing: theme.dp(14)

            Words {
                width: parent.width
                size: 13
                dim: true
                text: {
                    var parts = [page.story.sourceTitle, app.date(page.story.publishedAt, "d MMMM yyyy"), app.topicName(page.story.topic)]
                    if (page.paragraphs.length) parts.push(app.tr("reader_minutes_short", [app.session.minutes(page.paragraphs)]))
                    return parts.join(" · ")
                }
            }
            Words { objectName: "title"; width: parent.width; font.family: theme.headline; size: 31 * Math.min(theme.textScale, 1.4); lineHeight: 0.86; bottomPadding: theme.dp(6); text: page.story.title; Accessible.role: Accessible.Heading; Accessible.name: text }
            Words { width: parent.width; visible: text !== ""; dim: true; size: 14; text: page.story.author }
            Image {
                readonly property bool wanted: page.story.image !== "" && app.session.pref("images", true) && !app.session.offline
                visible: wanted && status === Image.Ready
                width: parent.width
                height: implicitWidth > 0 ? Math.min(theme.dp(420), width * implicitHeight / implicitWidth) : 0
                source: wanted ? page.story.image : ""
                asynchronous: true
                sourceSize: Qt.size(1320, 0)
                fillMode: Image.PreserveAspectCrop
                clip: true
            }
            // How many marks there are, and a way to each of them that needs no aim.
            Press {
                objectName: "markCount"
                visible: app.session.lens && !page.loading && page.paragraphs.length > 0
                enabled: page.marks.length > 0
                opacity: down ? 0.6 : 1
                width: parent.width
                label: page.marks.length ? app.tr(page.marks.length === 1 ? "lens_count_one" : "lens_count_many", [page.marks.length]) : app.tr("lens_count_none")
                onClicked: { note.kind = "marks"; note.show() }
                Rectangle { id: sample; width: theme.dp(18); height: theme.dp(2); color: theme.mark; anchors.verticalCenter: parent.verticalCenter }
                Words { anchors { left: sample.right; leftMargin: theme.dp(8); right: parent.right; verticalCenter: parent.verticalCenter } text: parent.label; size: 14; dim: true; Accessible.ignored: true }
            }
            Words { width: parent.width; visible: page.loading; dim: true; text: app.tr("reader_fetching") }
            Repeater {
                id: body
                objectName: "paragraphs"
                model: page.shown
                Passage {
                    objectName: "paragraph" + index
                    width: column.width
                    body: modelData
                    marks: page.marksOf(index)
                    words: app.session.hasDictionary
                    onMarkPressed: page.ask(mark)
                    onWordHeld: page.look(word)
                }
            }
            Words {
                objectName: "missing"
                width: parent.width
                visible: !page.loading && !page.paragraphs.length
                dim: true
                text: app.tr(app.session.offline ? "offline_no_text" : "reader_no_text_here")
            }
            Words { width: parent.width; visible: !page.loading && page.paragraphs.length > 0; dim: true; size: 13; horizontalAlignment: Text.AlignHCenter; topPadding: theme.dp(12); text: app.tr("reader_end_of_article") }
            TextButton { visible: page.story.link !== "" && !page.loading; anchors.horizontalCenter: parent.horizontalCenter; label: app.tr("reader_full_story"); onClicked: app.openLink(page.story.link) }
            Item {
                width: parent.width
                height: theme.dp(56)
                TextButton { objectName: "previous"; anchors.left: parent.left; visible: page.index > 0; label: app.tr("reader_previous"); onClicked: page.go(-1) }
                TextButton { objectName: "next"; anchors.right: parent.right; visible: page.index >= 0 && page.index < page.ids.length - 1; label: app.tr("reader_next"); onClicked: page.go(1) }
            }
        }
    }

    Sheet {
        id: note
        objectName: "note"
        anchors.fill: parent
        property string kind: ""         // marks, mark or word
        property var mark: null
        property string word: ""
        property var found: null
        title: kind === "mark" && mark ? app.tr("reader_quote", [mark.text]) : kind === "word" ? (found ? found.word : word) : app.tr("lens_marks")

        // One mark, and why it is one.
        Words { objectName: "why"; width: parent.width; visible: note.kind === "mark"; size: 16; text: note.mark ? app.tr("lens_" + note.mark.category) : "" }
        Words { width: parent.width; visible: note.kind === "mark"; dim: true; size: 14; text: app.tr("lens_opinion") }
        Flow {
            width: parent.width
            topPadding: theme.dp(8)
            spacing: theme.dp(8)
            visible: note.kind === "mark"
            TextButton {
                objectName: "silence"
                label: app.tr("lens_silence")
                onClicked: {
                    if (note.mark.category === "custom") app.session.removeTerm(note.mark.term)
                    else app.session.silence(note.mark.term, true)
                    page.closeSheet()
                    app.say(app.tr("lens_silenced", [note.mark.term]))
                }
            }
            TextButton { label: app.tr("settings_word_list"); onClicked: { page.closeSheet(); app.openWords() } }
        }

        // All of them, in the order they come.
        Repeater {
            model: note.kind === "marks" ? page.marks : []
            Press {
                width: parent ? parent.width : 0
                label: modelData.text + ". " + app.tr("lens_" + modelData.category)
                onClicked: page.ask(modelData)
                Words { id: term; anchors.verticalCenter: parent.verticalCenter; text: modelData.text; size: 16; Accessible.ignored: true }
                Words { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: app.tr("lens_" + modelData.category); size: 13; dim: true; Accessible.ignored: true }
            }
        }

        // A word's meaning, set as a dictionary sets it.
        Words { objectName: "noMeaning"; width: parent.width; visible: note.kind === "word" && !note.found; dim: true; text: app.tr("lens_no_definition") }
        Repeater {
            objectName: "senses"
            model: note.kind === "word" && note.found ? note.found.senses : []
            Item {
                width: parent ? parent.width : 0
                height: sense.height + (modelData.group ? theme.dp(10) : 0)
                Words { id: number; anchors.top: sense.top; visible: modelData.number > 0; width: theme.dp(24); text: modelData.number ? modelData.number + "." : ""; size: 16; strong: true }
                Words { id: sense; anchors { bottom: parent.bottom; left: parent.left; right: parent.right; leftMargin: modelData.number || modelData.synonyms ? theme.dp(24) : 0 } size: 16; lineHeight: 1.2; dim: modelData.synonyms; font.italic: modelData.synonyms; text: modelData.text }
            }
        }
        Words { width: parent.width; visible: note.kind === "word" && !!note.found; dim: true; size: 12; topPadding: theme.dp(6); text: app.session.dictionary.name }
    }

    Shortcut { sequence: "L"; enabled: page.StackView.status === StackView.Active && !app.typing; onActivated: app.session.setPref("lens", !app.session.lens) }
    Shortcut { sequence: "Right"; enabled: page.StackView.status === StackView.Active && !app.typing; onActivated: page.go(app.rtl ? -1 : 1) }
    Shortcut { sequence: "Left"; enabled: page.StackView.status === StackView.Active && !app.typing; onActivated: page.go(app.rtl ? 1 : -1) }
    Shortcut { sequence: "S"; enabled: page.StackView.status === StackView.Active && !app.typing; onActivated: page.keep() }
    Shortcut { sequence: "O"; enabled: page.StackView.status === StackView.Active && !app.typing; onActivated: app.openLink(page.story.link) }
}
