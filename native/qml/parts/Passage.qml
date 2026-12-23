import QtQuick 2.12

/**
 * A paragraph of an article, with the lens's marks under it and every word in it
 * within reach: a press on a mark asks about the mark, a long press or a right click
 * on any word asks what it means. The marks are lines drawn by the text's own
 * measure, so that they never look like links and never change a line's length.
 */
Item {
    id: passage
    property string body: ""
    property var marks: []
    property bool words: false          // whether a word can be looked up
    readonly property string text: body
    signal markPressed(var mark)
    signal wordHeld(string word)

    implicitHeight: copy.height

    function markAt(x, y) {
        var at = copy.positionAt(x, y)
        // A place between two letters belongs to either of them.
        return marks.filter(function (m) { return at >= m.start && at <= m.end })[0] || null
    }
    /** The lines under one mark: more than one where a phrase runs on to the next line. */
    function underlines(m) {
        var out = []
        for (var i = m.start; i < m.end; i++) {
            var here = copy.positionToRectangle(i)
            var next = copy.positionToRectangle(i + 1)
            var right = next.y === here.y ? next.x : here.x + metrics.advanceWidth(body.charAt(i))
            var last = out[out.length - 1]
            if (last && last.y === here.y) { last.from = Math.min(last.from, here.x, right); last.to = Math.max(last.to, here.x, right) }
            else out.push({ y: here.y, h: here.height, from: Math.min(here.x, right), to: Math.max(here.x, right) })
        }
        return out
    }
    function measure() {
        var out = []
        if (width > 0) marks.forEach(function (m) { out = out.concat(underlines(m)) })
        lines.model = out
    }
    onMarksChanged: Qt.callLater(measure)
    onWidthChanged: Qt.callLater(measure)

    FontMetrics { id: metrics; font: copy.font }
    TextEdit {
        id: copy
        width: parent.width
        readOnly: true
        activeFocusOnPress: false
        activeFocusOnTab: false
        wrapMode: TextEdit.Wrap
        textFormat: TextEdit.RichText
        // Everything a feed could write is escaped, so nothing in it is markup.
        text: "<p style='margin-top:0px; margin-bottom:0px; line-height:145%'>" + passage.body.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;") + "</p>"
        color: theme.ink
        font { family: theme.reading; pixelSize: Math.round(theme.dp(18) * theme.textScale) }
        Accessible.role: Accessible.StaticText
        Accessible.name: passage.body
        onContentSizeChanged: Qt.callLater(passage.measure)
    }
    Repeater {
        id: lines
        Rectangle {
            x: modelData.from
            y: modelData.y + metrics.height + theme.dp(1)
            width: modelData.to - modelData.from
            height: Math.max(1, theme.dp(1.5))
            color: theme.mark
        }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        function look(mouse) {
            var word = passage.words ? app.session.wordAt(passage.body, copy.positionAt(mouse.x, mouse.y)) : ""
            if (word !== "") passage.wordHeld(word)
        }
        onClicked: {
            if (mouse.button === Qt.RightButton) { look(mouse); return }
            var mark = passage.markAt(mouse.x, mouse.y)
            if (mark) passage.markPressed(mark)
        }
        onPressAndHold: look(mouse)
    }
}
