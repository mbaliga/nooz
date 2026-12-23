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
        lens: "<path d='M3 12c3-4.500 6-6.500 9-6.500s6 2 9 6.500c-3 4.500-6 6.500-9 6.500s-6-2-9-6.500z'/><circle cx='12' cy='12' r='2.800'/>",
        lensOn: "<path fill='INK' d='M3 12c3-4.500 6-6.500 9-6.500s6 2 9 6.500c-3 4.500-6 6.500-9 6.500s-6-2-9-6.500z'/><circle cx='12' cy='12' r='3' fill='FIELD' stroke='none'/>",
        list: "<path d='M4 7h16M4 12h16M4 17h16'/>",
        paper: "<path d='M4 5h16v14H4zM7 9h10M7 13h4M7 16h4M14 13h3v3h-3z'/>",
        earlier: "<path d='M14 6l-6 6 6 6'/>",
        later: "<path d='M10 6l6 6-6 6'/>",
        check: "<path d='M5 13l4 4L19 7'/>"
    })
    width: theme.dp(size)
    height: theme.dp(size)
    sourceSize: Qt.size(width * 2, height * 2)
    // What points back or on points the other way in a right-to-left language.
    mirror: app.rtl && (name === "back" || name === "earlier" || name === "later")
    source: {
        if (!paths[name]) return ""
        var ink = String(color).replace(/^#ff(?=.{6}$)/i, "#")
        return "data:image/svg+xml;utf8," + encodeURIComponent("<svg xmlns='http://www.w3.org/2000/svg' width='48' height='48' viewBox='0 0 24 24' fill='none' stroke='"
            + ink + "' stroke-width='1.6' stroke-linecap='round' stroke-linejoin='round'>" + paths[name].replace(/INK/g, ink).replace(/FIELD/g, String(theme.field)) + "</svg>")
    }
}
