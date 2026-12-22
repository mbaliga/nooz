import QtQuick 2.12
import QtQuick.Window 2.12
import "qml"

// Nooz in a window of its own. `desktop` is the small C++ object in main.cpp.
Window {
    id: root
    title: "Nooz"
    minimumWidth: 360
    minimumHeight: 480
    color: nooz.theme.field
    visible: true

    App {
        id: nooz
        objectName: "nooz"
        anchors.fill: parent
        version: Qt.application.version
        systemDark: palette.window.hslLightness < 0.5
        host: ({
            importFile: function (done) { var text = desktop.openText(nooz.tr("edit_import_opml")); if (text !== "") done(text) },
            exportFile: function (name, text, done) { var how = desktop.saveText(nooz.tr("edit_export_opml"), name, text); if (how !== 0) done(how > 0) }
        })
    }
    SystemPalette { id: palette }

    Component.onCompleted: {
        var g = desktop.windowSize()
        width = g.width
        height = g.height
        nooz.start()
    }
    onClosing: desktop.keepWindowSize(Qt.size(width, height))
}
