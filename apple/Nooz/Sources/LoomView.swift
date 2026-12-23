import NoozKit
import SwiftUI

/// A day, or a span of days, two ways: woven, where what flowed falls to a waist and only
/// what was read comes out below, and in contrast, topic by topic.
struct LoomView: View {
    @EnvironmentObject private var model: Model
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var span = 1
    @State private var back = 0
    @State private var order = "flowed"
    @State private var contrasted = false
    @State private var loom: Loom?
    @State private var chosen = ""
    @State private var drawn = 0.0

    private var stream: Band? { loom?.woven.bands.first { $0.topic == chosen } }
    private struct Asked: Equatable { let span: Int, back: Int, order: String }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Button(model.tr("loom_earlier"), systemImage: "chevron.backward") { back += 1 }.disabled(loom?.earlier != true)
                Spacer()
                Text(days).font(.hyle(17, bold: true, relativeTo: .headline))
                Spacer()
                Button(model.tr("loom_later"), systemImage: "chevron.forward") { back -= 1 }.disabled(back == 0)
            }
            .labelStyle(.iconOnly).buttonStyle(.plain).padding(.horizontal, 24).frame(minHeight: 44)
            HStack(spacing: 20) {
                tab(model.tr("loom_strip_label"), !contrasted) { contrasted = false }
                tab(model.tr("loom_contrast"), contrasted) { contrasted = true }
                Spacer()
                ForEach([(1, "loom_day"), (7, "loom_week"), (30, "loom_month")], id: \.0) { days, key in
                    tab(model.tr(key), span == days) { span = days; back = 0; chosen = "" }
                }
            }
            .padding(.horizontal, 24)
            if let loom {
                if loom.woven.flowed == 0 {
                    Spacer()
                    Text(model.tr("loom_empty")).font(.hyle(16)).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(32)
                    Spacer()
                } else if contrasted {
                    ScrollView { ContrastView(loom: loom, order: $order).frame(maxWidth: 640).padding(24).frame(maxWidth: .infinity) }
                } else {
                    woven(loom)
                }
            } else { Spacer() }
        }
        .background(model.field)
        .task(id: Asked(span: span, back: back, order: order)) {
            let before = loom?.from
            loom = await model.loom(span: span, back: back, order: order)
            guard loom?.from != before else { return }
            chosen = ""
            drawn = still ? 1 : 0
            guard !still else { return }
            // The empty drawing has to have been shown once for the curtain to come down over it.
            try? await Task.sleep(nanoseconds: 60_000_000)
            withAnimation(.easeInOut(duration: 0.9)) { drawn = 1 }
        }
        .modifier(SheetFrame(title: model.tr("screen_loom")))
    }

    private var days: String {
        guard let loom else { return "" }
        let from = Date(timeIntervalSince1970: loom.from / 1000), last = Date(timeIntervalSince1970: loom.until / 1000 - 1)
        if span == 1 { return back == 0 ? model.tr("loom_today") : from.formatted(.dateTime.weekday(.wide).day().month(.wide)) }
        return from.formatted(.dateTime.day().month()) + " – " + last.formatted(.dateTime.day().month())
    }

    private func tab(_ words: String, _ on: Bool, _ press: @escaping () -> Void) -> some View {
        Button(action: press) {
            Text(words).font(.hyle(14, bold: on, relativeTo: .subheadline)).foregroundStyle(on ? .primary : .secondary).padding(.bottom, 4)
                .overlay(alignment: .bottom) { if on { Rectangle().frame(height: 2) } }.frame(minHeight: 36)
        }
        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }

    private func woven(_ loom: Loom) -> some View {
        VStack(spacing: 8) {
            GeometryReader { space in
                LoomCanvas(woven: loom.woven, chosen: chosen, ease: model.ease)
                    .mask(alignment: .top) { Rectangle().frame(height: space.size.height * drawn) }
                    .contentShape(Rectangle())
                    .onTapGesture { place in
                        Task {
                            let found = await model.topic(in: loom.woven, x: Double(place.x / space.size.width) * 420, y: Double(place.y / space.size.height) * 880)
                            chosen = found == chosen ? "" : found
                        }
                    }
                number(loom.woven.flowed, "loom_flowed_label", .leading).position(x: 70, y: space.size.height * 0.5)
                number(loom.woven.read, "loom_read_label", .trailing).position(x: space.size.width - 56, y: space.size.height * 0.68)
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(loom.spoken)
            .accessibilityValue(stream.map(line) ?? model.tr("loom_nothing_selected"))
            .accessibilityActions { ForEach(loom.woven.bands) { band in Button(line(band)) { chosen = band.topic } } }
            HStack(spacing: 8) {
                if let stream {
                    Circle().fill(Model.color(stream.topic)).overlay(Circle().stroke(.secondary, lineWidth: 0.5)).frame(width: 11, height: 11)
                    Text(line(stream)).font(.hyle(15, relativeTo: .subheadline))
                } else {
                    Text(model.tr("loom_inspector_read", loom.woven.flowed, loom.woven.read) + " · " + model.tr(loom.sources == 1 ? "loom_source_one" : "loom_source_many", loom.sources))
                        .font(.hyle(15, relativeTo: .subheadline)).foregroundStyle(.secondary)
                }
            }
            .frame(minHeight: 40).accessibilityHidden(true)
        }
        .frame(maxWidth: 620)
    }
    private func line(_ band: Band) -> String { model.tr("loom_stream_action", model.topicName(band.topic), band.flowed, band.read) }
    private func number(_ count: Int, _ key: String, _ side: HorizontalAlignment) -> some View {
        VStack(alignment: side, spacing: 0) {
            Text(count, format: .number.notation(.compactName)).font(.headline(44))
            Text(model.tr(key)).font(.hyle(14, relativeTo: .subheadline)).foregroundStyle(.secondary)
        }
        .fixedSize().allowsHitTesting(false)
    }
}

/// The day loom, drawn from loom.mjs's stations: a port of DayLoomCanvas.kt.
struct LoomCanvas: View {
    let woven: Woven
    let chosen: String
    let ease: [[Double]]
    var body: some View {
        Canvas { context, size in
            let sx = Double(size.width) / 420, sy = Double(size.height) / 880
            for band in woven.bands {
                context.fill(tube(band.stations, sx, sy), with: .color(Model.color(band.topic).opacity(chosen.isEmpty || chosen == band.topic ? 1 : 0.2)))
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

/// How much of what flowed reached the reader, each topic's share of the one beside its share
/// of the other, and where in the world the reading came from.
struct ContrastView: View {
    @EnvironmentObject private var model: Model
    let loom: Loom
    @Binding var order: String

    var body: some View {
        let c = loom.contrast
        VStack(alignment: .leading, spacing: 36) {
            VStack(alignment: .leading, spacing: 12) {
                heading("contrast_reach")
                GeometryReader { space in
                    let share: Double = c.read == 0 ? 0 : max(2, Double(space.size.width) * Double(c.read) / Double(max(1, c.flowed)))
                    ZStack(alignment: .leading) { Color.primary.opacity(0.14); Color.primary.frame(width: share) }
                }
                .frame(height: 14).accessibilityHidden(true)
                Text(model.tr("loom_inspector_read", c.flowed, c.read)).font(.hyle(16))
                Text(sources).font(.hyle(14, relativeTo: .subheadline)).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    heading("contrast_by_topic")
                    Spacer()
                    Menu {
                        Picker(model.tr("contrast_by_topic"), selection: $order) { ForEach(["flowed", "read", "gap"], id: \.self) { Text(model.tr("contrast_" + $0)).tag($0) } }
                    } label: { HStack(spacing: 4) { Text(model.tr("contrast_" + order)); Image(systemName: "arrow.down") }.font(.hyle(14, relativeTo: .subheadline)) }
                }
                if let gap = c.widest { Text(model.tr("contrast_widest_gap", model.topicName(gap.topic), gap.flowedShare, gap.readShare)).font(.hyle(14, relativeTo: .subheadline)).foregroundStyle(.secondary) }
                ForEach(c.rows) { row in
                    VStack(spacing: 4) {
                        HStack {
                            Text(model.topicName(row.topic)).font(.hyle(16))
                            Spacer()
                            Text(model.tr("contrast_share_pair", row.flowedShare, row.readShare)).font(.hyle(13, relativeTo: .footnote)).foregroundStyle(.secondary)
                        }
                        Dumbbell(row: row, most: c.most).frame(height: 14)
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(model.tr("loom_stream_action", model.topicName(row.topic), row.flowed, row.read))
                }
                HStack(spacing: 16) {
                    HStack(spacing: 6) { Circle().stroke(lineWidth: 2).frame(width: 10, height: 10); Text(model.tr("contrast_flowed")) }
                    HStack(spacing: 6) { Circle().frame(width: 10, height: 10); Text(model.tr("contrast_read")) }
                }
                .font(.hyle(13, relativeTo: .footnote)).foregroundStyle(.secondary).accessibilityHidden(true)
            }
            if let most = loom.regions.first?.read {
                VStack(alignment: .leading, spacing: 12) {
                    heading("loom_where_reading")
                    ForEach(loom.regions) { region in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(model.tr("loom_topic_count", model.regionName(region.region), region.read)).font(.hyle(15))
                            GeometryReader { space in let long: Double = max(4, Double(space.size.width) * Double(region.read) / Double(most)); Color.primary.frame(width: long) }.frame(height: 4).accessibilityHidden(true)
                        }
                    }
                }
            }
        }
    }
    private var sources: String {
        let silent = max(0, loom.sources - loom.delivered)
        return model.tr(loom.sources == 1 ? "loom_source_one" : "loom_source_many", loom.sources) + (silent > 0 ? " · " + model.tr("contrast_silent", silent) : "")
    }
    private func heading(_ key: String) -> some View { Text(model.tr(key)).font(.hyle(17, bold: true, relativeTo: .headline)).accessibilityAddTraits(.isHeader) }
}

private struct Dumbbell: View {
    @EnvironmentObject private var model: Model
    let row: Share
    let most: Int
    var body: some View {
        GeometryReader { space in
            let room = Double(space.size.width) - 12, y = Double(space.size.height) / 2
            let flowed = 6 + room * Double(row.flowedShare) / Double(most), read = 6 + room * Double(row.readShare) / Double(most)
            Path { $0.move(to: CGPoint(x: 6, y: y)); $0.addLine(to: CGPoint(x: 6 + room, y: y)) }.stroke(.quaternary)
            Path { $0.move(to: CGPoint(x: flowed, y: y)); $0.addLine(to: CGPoint(x: read, y: y)) }.stroke(Model.color(row.topic), lineWidth: 3)
            Circle().fill(model.field).overlay(Circle().stroke(lineWidth: 2)).frame(width: 11, height: 11).position(x: flowed, y: y)
            Circle().frame(width: 10, height: 10).position(x: read, y: y)
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}
