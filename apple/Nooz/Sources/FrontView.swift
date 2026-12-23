import NoozKit
import SwiftUI

/// The Stand as a newspaper sets it: one column on an iPhone, two or three where there is
/// room. What goes where is front.mjs's to say, and the page ends.
struct FrontView: View {
    @EnvironmentObject private var model: Model
    @Environment(\.openURL) private var openURL
    let front: FrontPage
    let open: (Story) -> Void
    let openTopic: (String) -> Void
    let openAll: () -> Void
    let openLoom: () -> Void

    @State private var width = 0.0
    private let gutter = 32.0
    private var side: Double { width > 700 ? 32 : 16 }
    private var inner: Double { min(max(0, width - side * 2), 1120) }
    private var columns: Int { inner >= 900 ? 3 : inner >= 600 ? 2 : 1 }
    private var one: Double { (inner - gutter * Double(columns - 1)) / Double(columns) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                dateline
                top
                topics
                VStack(spacing: 14) {
                    Text(model.tr("front_end", front.shown, front.total)).font(.hyle(13, relativeTo: .footnote)).foregroundStyle(.secondary)
                    Button(model.tr("front_all"), action: openAll).buttonStyle(.bordered)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 32)
            }
            .frame(width: inner)
            .frame(maxWidth: .infinity)
        }
        .background(model.field)
        .background { GeometryReader { space in Color.clear.onAppear { width = space.size.width }.onChange(of: space.size.width) { width = $0 } } }
        .onChange(of: columns) { model.frontColumns = $0 }
        .refreshable { await model.refresh() }
        .overlay(alignment: .top) { if model.refreshing { ProgressView(value: Double(model.landed), total: Double(max(1, model.total))) } }
        .accessibilityIdentifier("front")
    }

    @ViewBuilder private var dateline: some View {
        HStack {
            Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
            Spacer()
            Text(model.tr(model.sources.count == 1 ? "loom_source_one" : "loom_source_many", model.sources.count))
        }
        .font(.hyle(13, relativeTo: .footnote)).foregroundStyle(.secondary).padding(.vertical, 8)
        VStack(spacing: 2) { Rectangle().frame(height: 1.5); Rectangle().frame(height: 1) }.accessibilityHidden(true)
        if !model.today.isEmpty { Button(action: openLoom) { FlowBar(flow: model.today) }.buttonStyle(.plain).padding(.top, 12) }
        if let line = model.status { Text(line).font(.hyle(13, relativeTo: .footnote)).foregroundStyle(.secondary).padding(.top, 6) }
    }

    /// The lead, with the next stories and the almanac beside it where there is room.
    @ViewBuilder private var top: some View {
        if columns == 3 {
            HStack(alignment: .top, spacing: gutter / 2) {
                VStack(alignment: .leading, spacing: 0) { lead(42); almanac }.frame(width: one * 2 + gutter)
                Rectangle().fill(.quaternary).frame(width: 1).padding(.top, 14)
                VStack(alignment: .leading, spacing: 0) { seconds }.frame(width: one)
            }
        } else {
            lead(columns == 2 ? 38 : 31)
            if columns == 2 { HStack(alignment: .top, spacing: gutter) { seconds } } else { seconds }
            almanac
        }
    }

    private var topics: some View {
        HStack(alignment: .top, spacing: gutter) {
            ForEach(front.columns.indices, id: \.self) { n in
                VStack(alignment: .leading, spacing: 18) { ForEach(front.columns[n]) { section($0) } }.frame(width: one, alignment: .leading)
            }
        }
        .padding(.top, 14)
    }

    private func lead(_ size: Double) -> some View { FrontStory(story: front.lead, size: size, pictured: true, deck: 4) { open(front.lead) } }
    private var seconds: some View {
        ForEach(front.seconds) { story in
            VStack(spacing: 0) { hair; FrontStory(story: story, size: 23, deck: 2) { open(story) } }
        }
    }
    private var hair: some View { Rectangle().fill(.quaternary).frame(height: 1).accessibilityHidden(true) }

    private func section(_ section: TopicSection) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { openTopic(section.topic) } label: { SectionRule(title: model.topicName(section.topic), more: "\(section.total)") }.buttonStyle(.plain)
            ForEach(Array(section.stories.enumerated()), id: \.element.id) { index, story in
                if index > 0 { hair }
                FrontStory(story: story, size: 19) { open(story) }
            }
        }
    }

    /// Today in History: dated lines beside the news, with no claim that the two are connected.
    @ViewBuilder private var almanac: some View {
        if !model.history.isEmpty || model.historyFailed {
            VStack(alignment: .leading, spacing: 4) {
                SectionRule(title: model.tr("settings_today_in_history"), more: "")
                ForEach(model.history, id: \.self) { event in
                    if let url = URL(string: event.url) { Button { openURL(url) } label: { line(event) }.buttonStyle(.plain) } else { line(event) }
                }
                if model.historyFailed {
                    Button(model.tr("history_retry_notice", model.tr("history_no_answer"))) { Task { await model.loadHistory() } }.buttonStyle(.plain).foregroundStyle(.secondary).font(.hyle(15, relativeTo: .subheadline)).frame(minHeight: 44)
                } else if let credit = model.historyCredit, let page = URL(string: credit.page) {
                    Button(credit.credit) { openURL(page) }.buttonStyle(.plain).foregroundStyle(.secondary).font(.hyle(12, relativeTo: .caption)).frame(minHeight: 36)
                }
            }
            .padding(.top, 14)
        }
    }
}

private func line(_ event: HistoryEvent) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 10) {
        Text(verbatim: "\(event.year)").font(.headline(17)).frame(minWidth: 42, alignment: .leading)
        Text(event.text).font(.hyle(15, relativeTo: .subheadline)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
    }
    .padding(.vertical, 7).contentShape(Rectangle())
}

/// The head of a section: a rule, its name, and how many there are of it.
private struct SectionRule: View {
    let title: String
    let more: String
    var body: some View {
        VStack(spacing: 8) {
            Rectangle().frame(height: 1.5).accessibilityHidden(true)
            HStack { Text(title).font(.hyle(15, bold: true, relativeTo: .subheadline)); Spacer(); Text(more).font(.hyle(14, relativeTo: .subheadline)).foregroundStyle(.secondary) }
        }
        .padding(.vertical, 6).frame(minHeight: 44).contentShape(Rectangle())
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
}

/// A story as the front page sets it: its picture, headline, first lines, and where and when it is from.
struct FrontStory: View {
    @EnvironmentObject private var model: Model
    let story: Story
    let size: Double
    var pictured = false
    var deck = 0
    let open: () -> Void
    private var ink: Color { story.read ? .secondary : .primary }

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 7) {
                if pictured, model.shows(story.image) {
                    Color.clear.aspectRatio(1.66, contentMode: .fit).overlay { Picture(address: story.image) }.clipped().opacity(story.read ? 0.6 : 1).padding(.bottom, 6)
                }
                Text(story.title).font(.headline(size)).foregroundStyle(ink).lineLimit(6).fixedSize(horizontal: false, vertical: true)
                if deck > 0, !story.summary.isEmpty { Text(story.summary).font(.hyle(15, relativeTo: .subheadline)).foregroundStyle(ink).lineSpacing(2).lineLimit(deck).fixedSize(horizontal: false, vertical: true) }
                Text("\(story.sourceTitle) · \(story.date.formatted(.relative(presentation: .numeric, unitsStyle: .narrow)))").font(.hyle(12, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(1)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 12).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(story.read ? model.tr("list_read") : "")
    }
}
