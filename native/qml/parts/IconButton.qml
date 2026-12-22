import QtQuick 2.12

Press {
    property alias icon: glyph.name
    Icon { id: glyph; anchors.centerIn: parent }
}
