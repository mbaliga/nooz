import NoozGlance
import SwiftUI

/// The day loom, drawn from loom.mjs's stations: a port of DayLoomCanvas.kt.
struct LoomCanvas: View {
    let woven: Woven
    let ease: [[Double]]
    let color: (String) -> Color
    var body: some View {
        Canvas { context, size in
            let sx = Double(size.width) / 420, sy = Double(size.height) / 880
            for band in woven.bands {
                context.fill(tube(band.stations, sx, sy), with: .color(color(band.topic)))
            }
            // Nothing read: the shape that reading would have drawn, as an absence.
            if woven.read == 0 {
                for y in stride(from: 534.0, to: 880, by: 14) {
                    let half = 70 * (y - 520) / 360
                    for x in stride(from: 210 - half, through: 210 + half, by: 10) {
                        context.fill(Path(ellipseIn: CGRect(x: x * sx - 1.5, y: y * sy - 1.5, width: 3, height: 3)), with: .color(.secondary.opacity(0.4)))
                    }
                }
            }
        }
        // Both ends run out into the page.
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.11), .init(color: .black, location: 0.89), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
    }

    private func tube(_ s: [Station], _ sx: Double, _ sy: Double) -> Path {
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * sx, y: y * sy) }
        var path = Path()
        guard s.count > 1, ease.count >= s.count - 1 else { return path }
        path.move(to: at(s[0].x - s[0].w / 2, s[0].y))
        for i in 1..<s.count {
            let a = s[i - 1], b = s[i], d = b.y - a.y, k = ease[i - 1]
            path.addCurve(to: at(b.x - b.w / 2, b.y), control1: at(a.x - a.w / 2, a.y + d * k[0]), control2: at(b.x - b.w / 2, b.y - d * k[1]))
        }
        path.addLine(to: at(s[s.count - 1].x + s[s.count - 1].w / 2, s[s.count - 1].y))
        for i in stride(from: s.count - 1, to: 0, by: -1) {
            let a = s[i - 1], b = s[i], d = b.y - a.y, k = ease[i - 1]
            path.addCurve(to: at(a.x + a.w / 2, a.y), control1: at(b.x + b.w / 2, b.y - d * k[1]), control2: at(a.x + a.w / 2, a.y + d * k[0]))
        }
        path.closeSubpath()
        return path
    }
}
