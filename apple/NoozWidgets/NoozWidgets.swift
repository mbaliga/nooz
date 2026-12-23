import NoozGlance
import SwiftUI
import WidgetKit

// Two widgets, drawn from the one file the app leaves for them. They ask the network for
// nothing and send no notifications; what they show is as new as the app's last fetch.

struct Moment: TimelineEntry {
    let date: Date
    let glance: Glance?
}

struct Moments: TimelineProvider {
    func placeholder(in context: Context) -> Moment { Moment(date: .now, glance: nil) }
    func getSnapshot(in context: Context, completion: @escaping (Moment) -> Void) { completion(Moment(date: .now, glance: Glance.read())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Moment>) -> Void) {
        let glance = Glance.read()
        // Drawn again at midnight, when "today" has become a date. Any other change comes from the app.
        let midnight = Calendar.current.startOfDay(for: .now.addingTimeInterval(86_400 + 7_200))
        completion(Timeline(entries: [Moment(date: .now, glance: glance), Moment(date: midnight, glance: glance)], policy: .never))
    }
}

private struct Paper: ViewModifier {
    let theme: String
    @Environment(\.colorScheme) private var scheme
    private var dark: Bool { theme == "dark" || (theme == "system" && scheme == .dark) }
    private var field: Color {
        dark ? Color(red: 0x12 / 255, green: 0x12 / 255, blue: 0x12 / 255) : theme == "white" ? .white : Color(red: 0xF7 / 255, green: 0xF6 / 255, blue: 0xF3 / 255)
    }
    func body(content: Content) -> some View {
        let inked = content.environment(\.colorScheme, dark ? .dark : .light)
        if #available(iOS 17.0, *) { inked.containerBackground(for: .widget) { field } } else { inked.padding(16).background(field) }
    }
}

private struct HeadlinesEntry: View {
    @Environment(\.widgetFamily) private var family
    let moment: Moment
    var body: some View {
        Group {
            if let glance = moment.glance { HeadlinesGlance(glance: glance, rows: family == .systemSmall ? 1 : family == .systemLarge ? 5 : 3) } else { Text(verbatim: "Nooz").font(.custom("HylePrintRegular", size: 26)) }
        }
        // A small widget is one press, whatever is in it.
        .widgetURL(family == .systemSmall ? moment.glance?.stories.first?.url : Glance.home)
        .modifier(Paper(theme: moment.glance?.theme ?? "system"))
    }
}
private struct LoomEntry: View {
    let moment: Moment
    var body: some View {
        Group {
            if let glance = moment.glance { LoomGlance(glance: glance, current: Calendar.current.isDate(glance.date, inSameDayAs: moment.date)) } else { Text(verbatim: "Nooz").font(.custom("HylePrintRegular", size: 26)) }
        }
        .modifier(Paper(theme: moment.glance?.theme ?? "system"))
    }
}

struct HeadlinesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "headlines", provider: Moments()) { HeadlinesEntry(moment: $0) }
            .configurationDisplayName("Headlines from your sources")
            .description("The newest stories Nooz has fetched, in order of time.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
struct LoomWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "loom", provider: Moments()) { LoomEntry(moment: $0) }
            .configurationDisplayName("Flowed and read, today")
            .description("What your sources sent today, and how much of it you read.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct NoozWidgets: WidgetBundle {
    var body: some Widget {
        HeadlinesWidget()
        LoomWidget()
    }
}
