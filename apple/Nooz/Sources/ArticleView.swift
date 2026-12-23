import NoozKit
import SwiftUI

/// One story, whole: from this device when it is here, from its own page when it is not.
struct ArticleView: View {
    @EnvironmentObject private var model: Model
    @Environment(\.openURL) private var openURL
    let story: Story
    var siblings: [Story] = []
    var go: ((Story) -> Void)?

    @State private var paragraphs: [String] = []
    @State private var loading = true
    @State private var minutes = 0
    @State private var typography = false
    @State private var marks: [Mark] = []
    @State private var question: Question?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(byline).font(.hyle(13, relativeTo: .footnote)).foregroundStyle(.secondary)
                Text(story.title).font(.headline(32)).accessibilityAddTraits(.isHeader)
                if !story.author.isEmpty { Text(story.author).font(.hyle(14, relativeTo: .subheadline)).foregroundStyle(.secondary) }
                if model.shows(story.image) { Picture(address: story.image).frame(maxWidth: .infinity).frame(height: 240).clipped() }
                if model.lens, !loading, !paragraphs.isEmpty { count }
                if loading {
                    HStack { ProgressView(); Text(model.tr("reader_fetching")).foregroundStyle(.secondary) }
                } else {
                    ForEach(shown.indices, id: \.self) { passage($0) }
                    if paragraphs.isEmpty {
                        Text(model.tr(model.offline ? "offline_no_text" : "reader_no_text_here")).font(.hyle(15)).foregroundStyle(.secondary)
                    } else {
                        Text(model.tr("reader_end_of_article")).font(.hyle(13, relativeTo: .footnote)).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                    }
                    if let link { Button(model.tr("reader_full_story")) { openURL(link) }.buttonStyle(.bordered).frame(maxWidth: .infinity) }
                    HStack {
                        if let before { Button(model.tr("reader_previous")) { go?(before) } }
                        Spacer()
                        if let after { Button(model.tr("reader_next")) { go?(after) } }
                    }
                    .buttonStyle(.bordered)
                }
            }
            .frame(maxWidth: 660, alignment: .leading)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .background(model.field)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button(model.tr("save_story"), systemImage: model.isSaved(story) ? "bookmark.fill" : "bookmark") { Task { await model.toggleSaved(story) } }
                    .accessibilityAddTraits(model.isSaved(story) ? .isSelected : [])
                if let link {
                    ShareLink(item: link, subject: Text(story.title)) { Label(model.tr("reader_share_item"), systemImage: "square.and.arrow.up") }
                    Button(model.tr("reader_open_in_browser"), systemImage: "safari") { openURL(link) }
                }
                Button(model.tr("reader_lens_toggle"), systemImage: model.lens ? "eye.fill" : "eye") { model.set(lens: !model.lens) }
                    .accessibilityAddTraits(model.lens ? .isSelected : [])
                Button(model.tr("reading_typography"), systemImage: "textformat.size") { typography.toggle() }
                    .popover(isPresented: $typography) { Form { Typography() }.environmentObject(model).frame(minWidth: 320, minHeight: 420) }
            }
        }
        .task {
            await model.markRead(story)
            paragraphs = await model.text(of: story)
            minutes = await model.minutes(paragraphs)
            marks = await model.marks(in: paragraphs)
            loading = false
        }
        .onChange(of: model.lensOff) { _ in Task { marks = await model.marks(in: paragraphs) } }
        .onChange(of: model.lensOwn) { _ in Task { marks = await model.marks(in: paragraphs) } }
        .sheet(item: $question) { AnswerView(question: $0, marks: marks, paragraphs: paragraphs).environmentObject(model) }
    }

    private var shown: [String] { paragraphs.isEmpty ? [story.summary] : paragraphs }

    private func passage(_ index: Int) -> some View {
        let own: [Mark] = model.lens && !paragraphs.isEmpty ? marks.filter { $0.paragraph == index } : []
        let define: ((String) -> String)? = model.dictionary?.id.isEmpty == false ? { word in model.tr("lens_define_word", word) } : nil
        return Passage(
            text: shown[index], marks: own, font: model.readingFace(18), spacing: 7 * model.textScale, define: define,
            press: { mark in question = .mark(mark) },
            look: { word in question = .word(word) },
            describe: { mark in mark.text + ". " + model.tr("lens_" + mark.category) }
        )
        .id("\(index) \(typeSize)")
    }

    /// How many marks there are, and a way to each of them that needs no aim.
    private var count: some View {
        Button { question = .marks } label: {
            HStack(spacing: 8) {
                Color(uiColor: Model.mark).frame(width: 18, height: 2)
                Text(marks.isEmpty ? model.tr("lens_count_none") : model.tr(marks.count == 1 ? "lens_count_one" : "lens_count_many", marks.count)).font(.hyle(14, relativeTo: .subheadline)).foregroundStyle(.secondary)
            }
            .frame(minHeight: 36)
        }
        .buttonStyle(.plain).disabled(marks.isEmpty)
    }

    private var link: URL? { story.link.isEmpty ? nil : URL(string: story.link) }
    private var byline: String {
        var parts = [story.sourceTitle, story.date.formatted(date: .long, time: .omitted), model.topicName(story.topic)]
        if !paragraphs.isEmpty { parts.append(model.tr("reader_minutes_short", minutes)) }
        return parts.joined(separator: " · ")
    }
    private var place: Int? { go == nil ? nil : siblings.firstIndex { $0.id == story.id } }
    private var before: Story? { place.flatMap { $0 > 0 ? siblings[$0 - 1] : nil } }
    private var after: Story? { place.flatMap { $0 + 1 < siblings.count ? siblings[$0 + 1] : nil } }
}

/// Theme, face and size: the same over an article and in Settings.
struct Typography: View {
    @EnvironmentObject private var model: Model
    var body: some View {
        Picker(model.tr("settings_theme"), selection: Binding(get: { model.theme }, set: { model.set(theme: $0) })) {
            Text(model.tr("theme_system")).tag("system")
            Text(model.tr("theme_white")).tag("white")
            Text(model.tr("theme_paper")).tag("paper")
            Text(model.tr("theme_dark")).tag("dark")
        }
        Picker(model.tr("settings_font"), selection: Binding(get: { model.font }, set: { model.set(font: $0) })) {
            Text(verbatim: "Hyle Grotesk").tag("grotesk")
            Text(verbatim: "PT Serif").tag("serif")
            Text(verbatim: "Hyle Print").tag("print")
        }
        Stepper(value: Binding(get: { model.textScale }, set: { model.set(textScale: ($0 * 10).rounded() / 10) }), in: 0.8...2.2, step: 0.1) {
            Text(model.tr("settings_text_size") + " · " + model.tr("reading_font_size_value", Int((model.textScale * 100).rounded())))
        }
    }
}
