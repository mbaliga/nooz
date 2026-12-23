import QtQuick 2.12
import Lomiri.Components 1.3
import Lomiri.Content 1.3

// The system's own share sheet and file picker.
Item {
    id: hub
    property var transfer: null
    property var prepare: null       // fills an outgoing transfer
    property var received: null      // takes the text of an incoming file

    function share(title, url) {
        received = null
        prepare = function (t) {
            t.items = [item.createObject(hub, { url: url, name: title })]
            t.state = ContentTransfer.Charged
        }
        picker.contentType = ContentType.Links
        picker.handler = ContentHandler.Share
        picker.visible = true
    }
    function importFile(done) {
        prepare = null
        received = done
        picker.contentType = ContentType.Documents
        picker.handler = ContentHandler.Source
        picker.visible = true
    }
    function read(url) {
        var xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function () {
            if (xhr.readyState === XMLHttpRequest.DONE && hub.received) { hub.received(xhr.responseText); hub.received = null }
        }
        xhr.open("GET", url)
        xhr.send()
    }

    Component { id: item; ContentItem { } }
    Rectangle { anchors.fill: parent; visible: picker.visible; color: theme.palette.normal.background }
    ContentPeerPicker {
        id: picker
        anchors.fill: parent
        visible: false
        showTitle: true
        onPeerSelected: {
            visible = false
            hub.transfer = peer.request()
            if (hub.prepare) hub.prepare(hub.transfer)
        }
        onCancelPressed: visible = false
    }
    Connections {
        target: hub.transfer
        onStateChanged: {
            if (hub.received && hub.transfer.state === ContentTransfer.Charged && hub.transfer.items.length) hub.read(hub.transfer.items[0].url)
        }
    }
}
