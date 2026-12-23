import NoozGlance
import SwiftUI

// What the two widgets show. In the app as well, so that the tests can look at them.
// The rules are the Android widgets' (docs/widgets.md): newest first and nothing else,
// every total says from how many sources, the list says where it ends, nothing counts
// what was not done, and colour never says anything alone, so there is none here.

private func face(_ name: String, _ size: Double) -> Font { .custom(name, size: size, relativeTo: size > 24 ? .title : .body) }
private let headline = "HylePrintRegular", plain = "HyleGroteskClassicRegular"

struct HeadlinesGlance: View {
    let glance: Glance
    let rows: Int
    var body: some View {
        let shown = Array(glance.stories.prefix(rows))
        VStack(alignment: .leading, spacing: 0) {
            ForEach(shown) { story in
                Link(destination: story.url) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(story.title).font(face(headline, rows == 1 ? 19 : 16)).lineLimit(rows == 1 ? 4 : rows > 3 ? 2 : 1).multilineTextAlignment(.leading).layoutPriority(1)
                        Text("\(story.sourceTitle) · \(story.date.formatted(date: .omitted, time: .shortened))").font(face(plain, 11)).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Spacer(minLength: 4)
            }
            Text(shown.isEmpty ? glance.say("glance_nothing") : glance.say(glance.sources == 1 ? "glance_end_one" : "glance_end_many", shown.count, glance.sources))
                .font(face(plain, 11)).foregroundStyle(.secondary).lineLimit(rows == 1 ? 2 : 1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct LoomGlance: View {
    let glance: Glance
    /// Whether what it was drawn from is today's.
    let current: Bool
    var body: some View {
        HStack(spacing: 14) {
            LoomCanvas(woven: glance.woven, ease: glance.ease) { topic in
                // Two strengths by turns, only to tell one band from the next.
                Color.primary.opacity((glance.woven.bands.firstIndex { $0.topic == topic } ?? 0) % 2 == 0 ? 0.75 : 0.4)
            }
            .frame(maxWidth: 110)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                count(glance.woven.flowed, "loom_flowed_label")
                count(glance.woven.read, "loom_read_label")
                Spacer(minLength: 0)
                Text(current ? glance.say("loom_today") : glance.date.formatted(.dateTime.day().month())).font(face(plain, 11)).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetURL(Glance.loom)
    }
    private func count(_ n: Int, _ key: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(n, format: .number.notation(.compactName)).font(face(headline, 26))
            Text(glance.say(key)).font(face(plain, 12)).foregroundStyle(.secondary)
        }
    }
}
