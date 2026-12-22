import QtQuick 2.12
import Lomiri.Components 1.3
import "qml"

// Nooz on Ubuntu Touch: the app in qml/ inside the system's own MainView, which
// gives it its grid, its light or dark theme, its keyboard and its private data.
MainView {
    id: root
    objectName: "mainView"
    applicationName: "@CLICK_NAME@"
    width: units.gu(45)
    height: units.gu(80)
    anchorToKeyboard: true

    App {
        id: nooz
        objectName: "nooz"
        anchors.fill: parent
        unit: units.gu(1) / 8
        systemDark: root.theme.name.indexOf("Dark") >= 0
        version: "@VERSION@"
        host: hub.status === Loader.Ready ? hub.item : null
    }

    // Sharing and opening a file go through the Content Hub. Where it is not
    // there, sharing copies the link and importing is not offered.
    Loader { id: hub; anchors.fill: parent; source: "ContentHub.qml" }

    Component.onCompleted: nooz.start()
}
