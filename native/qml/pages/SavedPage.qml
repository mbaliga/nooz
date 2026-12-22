import QtQuick 2.12
import QtQuick.Controls 2.12
import "../parts"

FocusScope {
    id: page
    readonly property bool isArticle: false
    property var saved: app.session.saved()
    Connections { target: app.session; onChanged: page.saved = app.session.saved() }

    Rectangle { anchors.fill: parent; color: theme.field }
    Header { id: header; title: app.tr("saved_title") }
    ListView {
        id: list
        objectName: "savedList"
        anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        clip: true
        focus: true
        activeFocusOnTab: true
        model: page.saved
        currentIndex: -1
        ScrollBar.vertical: ScrollBar { }
        Keys.onReturnPressed: if (currentItem) currentItem.clicked()
        delegate: StoryRow {
            width: list.width
            headline: modelData.title; source: modelData.sourceTitle; topic: modelData.topic; summary: modelData.summary
            image: modelData.image; published: modelData.publishedAt; saved: true
            onClicked: app.openStory(modelData.id, page.saved.map(function (s) { return s.id }))
        }
    }
    Column {
        visible: page.saved.length === 0
        anchors { centerIn: parent }
        width: parent.width - theme.dp(48)
        spacing: theme.dp(12)
        Words { width: parent.width; horizontalAlignment: Text.AlignHCenter; strong: true; size: 22; text: app.tr("saved_none") }
        Words { width: parent.width; horizontalAlignment: Text.AlignHCenter; dim: true; text: app.tr("saved_none_body") }
    }
}
