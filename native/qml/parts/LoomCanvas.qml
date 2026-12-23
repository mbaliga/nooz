import QtQuick 2.12

/** The day loom, drawn from loom.mjs's stations: a port of DayLoomCanvas.kt. */
Canvas {
    id: canvas
    property var loom: null
    property string chosen: ""
    onLoomChanged: requestPaint()
    onChosenChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    property color ground: theme.field
    onGroundChanged: requestPaint()
    Accessible.ignored: true

    function tube(ctx, s, sx, sy) {
        var ease = app.session.ease
        ctx.beginPath()
        ctx.moveTo((s[0].x - s[0].w / 2) * sx, 0)
        for (var i = 0; i + 1 < s.length; i++) {
            var a = s[i], b = s[i + 1], d = b.y - a.y
            ctx.bezierCurveTo((a.x - a.w / 2) * sx, (a.y + d * ease[i][0]) * sy, (b.x - b.w / 2) * sx, (b.y - d * ease[i][1]) * sy, (b.x - b.w / 2) * sx, b.y * sy)
        }
        for (i = s.length - 1; i > 0; i--) {
            var c = s[i], e = s[i - 1], up = e.y - c.y
            if (i === s.length - 1) ctx.lineTo((c.x + c.w / 2) * sx, c.y * sy)
            ctx.bezierCurveTo((c.x + c.w / 2) * sx, (c.y + up * ease[i - 1][1]) * sy, (e.x + e.w / 2) * sx, (e.y - up * ease[i - 1][0]) * sy, (e.x + e.w / 2) * sx, e.y * sy)
        }
        ctx.closePath()
    }
    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        if (!loom || !loom.bands.length || width < 1) return
        var sx = width / 420, sy = height / 880
        loom.bands.forEach(function (b) {
            tube(ctx, b.stations, sx, sy)
            ctx.globalAlpha = chosen !== "" && chosen !== b.topic ? 0.2 : 1
            ctx.fillStyle = theme.topicColor(b.topic)
            ctx.fill()
        })
        if (loom.read === 0) {
            // Nothing read: the shape that reading would have drawn, as an absence.
            ctx.globalAlpha = 0.35
            ctx.fillStyle = theme.inkDim
            var r = Math.max(1, 1.6 * sx)
            for (var y = 534; y < 880; y += 14) {
                var half = 70 * (y - 520) / 360
                for (var x = 210 - half; x <= 210 + half; x += 10) { ctx.beginPath(); ctx.arc(x * sx, y * sy, r, 0, Math.PI * 2); ctx.fill() }
            }
        }
        // Both ends run out into the page.
        ctx.globalAlpha = 1
        ctx.globalCompositeOperation = "destination-in"
        var fade = ctx.createLinearGradient(0, 0, 0, height)
        fade.addColorStop(0, "rgba(0,0,0,0)")
        fade.addColorStop(0.11, "rgba(0,0,0,1)")
        fade.addColorStop(0.89, "rgba(0,0,0,1)")
        fade.addColorStop(1, "rgba(0,0,0,0)")
        ctx.fillStyle = fade
        ctx.fillRect(0, 0, width, height)
    }
}
