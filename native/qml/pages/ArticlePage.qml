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
    function keep() { saved = !saved; app.session.setSaved(story.id, saved); app.say(app.tr(saved ? "saved_now" : "saved_gone")) }

    Rectangle { anchors.fill: parent; color: theme.field }
    Header {
        id: header
        IconButton { objectName: "save"; icon: page.saved ? "savedOn" : "saved"; checkable: true; checked: page.saved; label: app.tr("save_story"); onClicked: page.keep() }
        IconButton { objectName: "share"; visible: page.story.link !== ""; icon: "share"; label: app.tr("reader_share_item"); onClicked: app.shareLink(page.story.title, page.story.link) }
        IconButton { visible: page.story.link !== ""; icon: "out"; label: app.tr("reader_open_in_browser"); onClicked: app.openLink(page.story.link) }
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
            Words { objectName: "title"; width: parent.width; strong: true; size: 28 * Math.min(theme.textScale, 1.4); lineHeight: 1.05; text: page.story.title; Accessible.role: Accessible.Heading; Accessible.name: text }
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
            Words { width: parent.width; visible: page.loading; dim: true; text: app.tr("reader_fetching") }
            Repeater {
                id: body
                objectName: "paragraphs"
                model: page.loading ? [] : (page.paragraphs.length ? page.paragraphs : (page.story.summary ? [page.story.summary] : []))
                Text {
                    objectName: "paragraph" + index
                    width: column.width
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    text: modelData
                    color: theme.ink
                    lineHeight: 1.45
                    font { family: theme.reading; pixelSize: Math.round(theme.dp(18) * theme.textScale) }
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

    Shortcut { sequence: "Right"; enabled: page.StackView.status === StackView.Active && !app.typing; onActivated: page.go(app.rtl ? -1 : 1) }
    Shortcut { sequence: "Left"; enabled: page.StackView.status === StackView.Active && !app.typing; onActivated: page.go(app.rtl ? 1 : -1) }
    Shortcut { sequence: "S"; enabled: page.StackView.status === StackView.Active && !app.typing; onActivated: page.keep() }
    Shortcut { sequence: "O"; enabled: page.StackView.status === StackView.Active && !app.typing; onActivated: app.openLink(page.story.link) }
}
