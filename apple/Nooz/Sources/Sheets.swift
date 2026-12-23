import NoozKit
import SwiftUI
import UniformTypeIdentifiers

/// Every sheet has its name and one way out.
struct SheetFrame: ViewModifier {
    @EnvironmentObject private var model: Model
    @Environment(\.dismiss) private var dismiss
    let title: String
    func body(content: Content) -> some View {
        content.navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(model.tr("onboarding_done")) { dismiss() } } }
            .modifier(Notice(on: true))
    }
}

struct SavedView: View {
    @EnvironmentObject private var model: Model
    var body: some View {
        List {
            ForEach(model.saved) { story in NavigationLink(value: story) { StoryRow(story: story) } }
                .onDelete { places in let gone = places.map { model.saved[$0] }; Task { for s in gone { await model.toggleSaved(s) } } }
        }
        .listStyle(.plain)
        .overlay {
            if model.saved.isEmpty {
                VStack(spacing: 12) {
                    Text(model.tr("saved_none")).font(.hyle(22, bold: true, relativeTo: .title2))
                    Text(model.tr("saved_none_body")).font(.hyle(16)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }.padding(32)
            }
        }
        .navigationDestination(for: Story.self) { ArticleView(story: $0) }
        .modifier(SheetFrame(title: model.tr("saved_title")))
    }
}

struct SourcesView: View {
    @EnvironmentObject private var model: Model
    @State private var address = ""
    @State private var adding = false
    @State private var problem = ""
    @State private var choices: [Choice] = []
    @State private var query = ""
    @State private var importing = false
    @State private var opml = OpmlFile(text: "")
    @State private var exporting = false

    var body: some View {
        List {
            Section {
                HStack {
                    TextField(model.tr("edit_feed_or_site_url"), text: $address)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.go).onSubmit { add(address) }
                    if adding { ProgressView() } else { Button(model.tr("sources_add_button")) { add(address) }.disabled(address.trimmingCharacters(in: .whitespaces).isEmpty) }
                }
                if !problem.isEmpty { Label(problem, systemImage: "exclamationmark.triangle") }
                if !choices.isEmpty {
                    Text(model.tr("edit_pick_a_feed"))
                    ForEach(choices) { c in Button(c.title) { add(c.url) } }
                }
            } footer: { Text(model.tr("add_hint")) }

            if query.isEmpty, !model.sources.isEmpty {
                Section(model.tr("list_topic_count", model.tr("edit_selected"), model.sources.count)) { ForEach(model.sources) { SourceRow(source: $0) } }
            }
            ForEach(regions, id: \.self) { region in
                let found = model.starters.filter { $0.region == region && matches($0) }
                if !found.isEmpty {
                    Section {
                        if query.isEmpty {
                            DisclosureGroup(model.regionName(region)) { ForEach(found) { SourceRow(source: $0) } }
                        } else {
                            ForEach(found) { SourceRow(source: $0) }
                        }
                    }
                }
            }
            Section {
                Button(model.tr("edit_import_opml")) { importing = true }
                if !model.sources.isEmpty { Button(model.tr("edit_export_opml")) { Task { opml = OpmlFile(text: await model.exportOpml()); exporting = true } } }
            }
        }
        .searchable(text: $query, prompt: model.tr("edit_search_sources"))
        .fileImporter(isPresented: $importing, allowedContentTypes: [UTType(filenameExtension: "opml") ?? .xml, .xml, .plainText]) { if case let .success(url) = $0 { Task { await model.importOpml(url) } } }
        .fileExporter(isPresented: $exporting, document: opml, contentType: .xml, defaultFilename: "nooz-sources.opml") { _ in }
        .modifier(SheetFrame(title: model.tr("sources_title")))
        .onDisappear { Task { await model.refresh() } }
    }

    private var regions: [String] { model.starters.reduce(into: []) { if !$0.contains($1.region) { $0.append($1.region) } } }
    private func matches(_ s: Source) -> Bool { query.isEmpty || s.title.localizedCaseInsensitiveContains(query) || s.url.localizedCaseInsensitiveContains(query) }
    private func add(_ typed: String) {
        guard !adding else { return }
        adding = true
        problem = ""
        choices = []
        Task {
            let r = await model.add(address: typed)
            if let name = r?.added { address = ""; model.notice = model.tr("edit_added_named", name) }
            else if let several = r?.choices { choices = several }
            else { problem = model.tr(r?.error ?? "net_offline") }
            adding = false
        }
    }
}

private struct SourceRow: View {
    @EnvironmentObject private var model: Model
    let source: Source
    var body: some View {
        Toggle(isOn: Binding(get: { model.has(source) }, set: { _ in Task { await model.toggle(source) } })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(source.title).font(.hyle(16))
                Text(source.lastError.flatMap { $0.isEmpty ? nil : model.tr($0) } ?? URL(string: source.url)?.host ?? "").font(.hyle(12, relativeTo: .caption)).foregroundStyle(.secondary)
            }
        }
    }
}

struct OpmlFile: FileDocument {
    static let readableContentTypes: [UTType] = [.xml]
    var text: String
    init(text: String) { self.text = text }
    init(configuration: ReadConfiguration) throws { text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self) }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: Data(text.utf8)) }
}

struct SettingsView: View {
    @EnvironmentObject private var model: Model
    var body: some View {
        Form {
            Section {
                Typography()
                Text(model.tr("reading_preview_text")).font(model.readingFont(18)).lineSpacing(7 * model.textScale)
            }
            Section {
                Toggle(model.tr("settings_show_feed_images"), isOn: Binding(get: { model.images }, set: { model.set(images: $0) }))
                Toggle(model.tr("reading_offline"), isOn: Binding(get: { model.offline }, set: { model.set(offline: $0) }))
            } footer: { Text(model.tr("offline_body")) }
            Section {
                Toggle(model.tr("settings_highlight_loaded"), isOn: Binding(get: { model.lens }, set: { model.set(lens: $0) }))
                NavigationLink(model.tr("settings_word_list")) { WordsView() }
            } footer: { Text(model.tr("settings_highlight_loaded_body")) }
            Section {
                Toggle(model.tr("settings_today_in_history"), isOn: Binding(get: { model.showsHistory }, set: { model.set(history: $0) }))
            } footer: { Text(model.tr("settings_today_in_history_body")) }
            Section {
                if let dictionary = model.dictionary {
                    LabeledContent(dictionary.name, value: dictionary.id.isEmpty ? "\(dictionary.megabytes) MB" : model.tr("settings_downloaded"))
                    if let landed = model.wordsLanded {
                        ProgressView(value: landed) { Text(model.tr("settings_downloading_dictionary")) }
                    } else if dictionary.id.isEmpty {
                        Button(model.tr("settings_download")) { Task { await model.getDictionary() } }
                    } else {
                        Button(model.tr("settings_remove"), role: .destructive) { Task { await model.removeDictionary() } }
                    }
                }
            } header: { Text(model.tr("settings_dictionary")) } footer: { Text(model.tr("settings_dictionary_body")) }
            Section {
                Picker(model.tr("keep_title"), selection: Binding(get: { model.keepOffline }, set: { model.set(keepOffline: $0) })) {
                    Text(model.tr("keep_none")).tag(0)
                    Text(model.tr("keep_newest", 25)).tag(25)
                    Text(model.tr("keep_newest", 100)).tag(100)
                }
            } footer: { Text(model.tr("keep_body")) }
            Section {
                Picker(model.tr("language_title"), selection: Binding(get: { model.language }, set: { model.set(language: $0) })) {
                    Text(model.tr("language_match")).tag("")
                    ForEach(model.languages) { Text(verbatim: $0.endonym).tag($0.tag) }
                }
            } footer: { Text(model.tr("language_explainer")) }
            Section(model.tr("settings_about")) {
                Text(model.tr("settings_about_body"))
                Text(model.tr("about_privacy"))
                Link(model.tr("settings_view_source"), destination: URL(string: "https://github.com/mbaliga/nooz")!)
                Text(verbatim: "Nooz " + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")).foregroundStyle(.secondary)
            }
        }
        .modifier(SheetFrame(title: model.tr("screen_settings")))
    }
}
