import QtQuick 2.12

// Colours, type and sizes. The values are the Android app's Tokens.kt and
// TopicPalette.kt; `check-theme` in tests/theme.test.mjs holds them together.
QtObject {
    id: theme

    property real unit: 1              // pixels in one density-independent pixel
    property string mode: "system"     // system, white, paper, dark
    property bool systemDark: false
    property string font: "grotesk"    // the article's face: grotesk, serif, print
    property real textScale: 1

    readonly property bool dark: mode === "dark" || (mode === "system" && systemDark)
    readonly property color field: dark ? "#121212" : (mode === "white" ? "#ffffff" : "#f7f6f3")
    readonly property color raised: dark ? "#1d1c1c" : (mode === "white" ? "#f7f6f3" : "#ffffff")
    readonly property color ink: dark ? "#ece8e4" : "#141414"
    readonly property color inkDim: dark ? "#9b9894" : "#70706c"
    readonly property color line: dark ? "#33302f" : "#dcdbd7"
    // The lens's own line: Android's muted red, and a lighter one where that would sink into the dark.
    readonly property color mark: dark ? "#e0705c" : "#c0442f"
    readonly property color focus: dark ? "#a593ff" : "#7867e6"

    readonly property var topicColors: ({
        politics: "#ddcc77", conflict: "#882255", business: "#88ccee", tech: "#332288", science: "#44aa99",
        climate: "#999933", health: "#cc6677", culture: "#aa4499", sport: "#117733", general: "#d9d9d9"
    })
    function topicColor(key) { return topicColors[key] || topicColors.general }

    function dp(n) { return Math.round(n * unit) }

    readonly property string sans: sansFile.name
    readonly property string wordmark: printFile.name
    readonly property string headline: printFile.name
    readonly property string reading: font === "serif" ? serifFile.name : (font === "print" ? printFile.name : sansFile.name)

    property FontLoader sansFile: FontLoader { source: "../fonts/hyle_grotesk_classic_regular.ttf" }
    property FontLoader sansBoldFile: FontLoader { source: "../fonts/hyle_grotesk_classic_bold.ttf" }
    property FontLoader printFile: FontLoader { source: "../fonts/hyle_print_regular.ttf" }
    property FontLoader printHeavyFile: FontLoader { source: "../fonts/hyle_print_heavy.ttf" }
    property FontLoader serifFile: FontLoader { source: "../fonts/pt_serif_regular.ttf" }
}
