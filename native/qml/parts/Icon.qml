import QtQuick 2.12

/** Line icons on a 24-unit grid, drawn in the ink of the theme. */
Image {
    id: icon
    property string name: ""
    property color color: theme.ink
    property real size: 24
    readonly property var paths: ({
        back: "<path d='M15 5l-7 7 7 7'/>",
        search: "<circle cx='11' cy='11' r='6'/><path d='M15.5 15.5L20 20'/>",
        close: "<path d='M6 6l12 12M18 6L6 18'/>",
        saved: "<path d='M7 4h10v16l-5-4-5 4z'/>",
        savedOn: "<path fill='INK' d='M7 4h10v16l-5-4-5 4z'/>",
        sources: "<path d='M5 6a13 13 0 0 1 13 13M5 12a7 7 0 0 1 7 7'/><circle cx='6' cy='18' r='1.2' fill='INK'/>",
        settings: "<path d='M4 7h9M17 7h3M4 17h3M11 17h9'/><circle cx='15' cy='7' r='2'/><circle cx='9' cy='17' r='2'/>",
        refresh: "<path d='M19 12a7 7 0 1 1-2-5M19 4v4h-4'/>",
        share: "<path d='M12 15V4M8 8l4-4 4 4M6 12v8h12v-8'/>",
        out: "<path d='M9 5H5v14h14v-4M13 5h6v6M19 5l-8 8'/>",
        type: "<path d='M4 18l4.500-12L13 18M5.500 14h6M15 18l2.500-7 2.500 7M16 16h3'/>",
        plus: "<path d='M12 5v14M5 12h14'/>",
        check: "<path d='M5 13l4 4L19 7'/>"
    })
    width: theme.dp(size)
    height: theme.dp(size)
    sourceSize: Qt.size(width * 2, height * 2)
    // "back" points the other way in a right-to-left language.
    mirror: name === "back" && app.rtl
    source: {
        if (!paths[name]) return ""
        var ink = String(color).replace(/^#ff(?=.{6}$)/i, "#")
        return "data:image/svg+xml;utf8," + encodeURIComponent("<svg xmlns='http://www.w3.org/2000/svg' width='48' height='48' viewBox='0 0 24 24' fill='none' stroke='"
            + ink + "' stroke-width='1.6' stroke-linecap='round' stroke-linejoin='round'>" + paths[name].replace(/INK/g, ink) + "</svg>")
    }
}
