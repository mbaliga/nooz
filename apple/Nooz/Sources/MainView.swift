import NoozKit
import SwiftUI

/// The front page first, on every size. On an iPhone the list of everything and each story
/// open over it; on an iPad a story opens with the list beside it.
struct MainView: View {
    @EnvironmentObject private var model: Model
    @Environment(\.horizontalSizeClass) private var size
    @State private var path: [Place] = []
    /// What Previous and Next go through: the stories in the order of the page that one was opened from.
    @State private var siblings: [Story] = []
    @State private var sheet: Sheet?
    @State private var columns = NavigationSplitViewVisibility.detailOnly

    enum Place: Hashable { case list, story(Story) }
    enum Sheet: String, Identifiable { case sources, saved, settings, loom; var id: String { rawValue } }

    var body: some View {
        Group {
            if size == .regular {
                NavigationSplitView(columnVisibility: $columns) {
                    // Rows that are pressed, not a selection: a selection that changes empties the stack beside it.
                    StandView(chosen: current?.id, title: "Nooz", beside: true, sheet: $sheet) { open($0, among: model.stories) }
                        .toolbar { if columns != .detailOnly { actions } }
                        .navigationSplitViewColumnWidth(min: 320, ideal: 380, max: 480)
                } detail: { stack }
                    .navigationSplitViewStyle(.balanced)
            } else { stack }
        }
        .sheet(item: $sheet) { which in
            NavigationStack {
                switch which {
                case .sources: SourcesView()
                case .saved: SavedView()
                case .settings: SettingsView()
                case .loom: LoomView().modifier(Roomy())
                }
            }
            .environmentObject(model)
            .environment(\.layoutDirection, model.rightToLeft ? .rightToLeft : .leftToRight)
        }
        .modifier(Notice(on: sheet == nil))
        .onOpenURL(perform: arrive)
        .onChange(of: path) { places in
            guard size == .regular else { return }
            if places.isEmpty { columns = .detailOnly }
        }
    }

    private var current: Story? { if case let .story(story) = path.last { return story }; return nil }

    private func open(_ story: Story, among: [Story]) {
        siblings = among
        // One story at a time: the next takes the place of the one before it.
        path = path.filter { $0 == .list } + [.story(story)]
        if size == .regular { columns = .all }
    }
    private func openAll(_ topic: String) {
        model.topic = topic
        if size == .regular { columns = .all } else { path = [.list] }
    }

    /// From a widget: nooz://story/<id>, nooz://loom or nooz://front.
    private func arrive(_ url: URL) {
        guard url.scheme == "nooz" else { return }
        sheet = nil
        switch url.host {
        case "story":
            let id = url.lastPathComponent
            Task { if let story = await model.story(id) { open(story, among: model.front?.stories ?? [story]) } }
        case "loom": path = []; sheet = .loom
        default: path = []
        }
    }

    private var stack: some View {
        NavigationStack(path: $path) {
            Group {
                if let front = model.front {
                    FrontView(front: front, open: { open($0, among: front.stories) }, openTopic: openAll, openAll: { openAll("") }, openLoom: { sheet = .loom })
                } else {
                    Nothing(sheet: $sheet).frame(maxWidth: .infinity, maxHeight: .infinity).background(model.field)
                }
            }
            .navigationTitle("Nooz").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { Text(verbatim: "Nooz").font(.headline(30)).fixedSize().accessibilityAddTraits(.isHeader) }
                if size != .regular || columns == .detailOnly { actions }
                if size != .regular, model.held > 0 {
                    ToolbarItem(placement: .topBarLeading) { Button(model.tr("front_all"), systemImage: "text.magnifyingglass") { openAll("") } }
                }
            }
            .navigationDestination(for: Place.self) { place in
                switch place {
                case .list: StandView(chosen: nil, title: model.tr("front_all"), sheet: $sheet) { open($0, among: model.stories) }.onDisappear { if path.isEmpty { model.clearFilter() } }
                case let .story(story): ArticleView(story: story, siblings: siblings) { open($0, among: siblings) }.id(story.id)
                }
            }
        }
    }

    @ToolbarContentBuilder private var actions: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button(model.tr("saved_title"), systemImage: "bookmark") { sheet = .saved }
            Button(model.tr("list_open_sources"), systemImage: "dot.radiowaves.up.forward") { sheet = .sources }
            Button(model.tr("list_settings"), systemImage: "slider.horizontal.3") { sheet = .settings }
        }
    }
}

/// A sheet as large as a page, where the system can make one: the Loom needs the height.
private struct Roomy: ViewModifier {
    func body(content: Content) -> some View { if #available(iOS 18.0, *) { content.presentationSizing(.page) } else { content } }
}

/// Says what just happened, on whichever page is in front: a sheet hides an alert that belongs to the page under it.
struct Notice: ViewModifier {
    @EnvironmentObject private var model: Model
    let on: Bool
    func body(content: Content) -> some View {
        content.alert(model.notice ?? "", isPresented: Binding(get: { on && model.notice != nil }, set: { if !$0 { model.notice = nil } })) {
            Button(model.tr("onboarding_done")) { model.notice = nil }
        }
    }
}

/// Everything that flowed in, newest first, with ways to narrow it.
struct StandView: View {
    @EnvironmentObject private var model: Model
    /// The story beside the list, where there is one.
    let chosen: String?
    let title: String
    var beside = false
    @Binding var sheet: MainView.Sheet?
    let open: (Story) -> Void

    var body: some View {
        List {
            if model.held > 0 {
                Section {
                    if beside { SearchField() }
                    Button { sheet = .loom } label: { FlowBar(flow: model.today) }.buttonStyle(.plain)
                    TopicChips()
                    if let line = model.status { Text(line).font(.hyle(13, relativeTo: .footnote)).foregroundStyle(.secondary) }
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
            ForEach(model.stories) { story in
                Button { open(story) } label: { StoryRow(story: story).contentShape(Rectangle()) }.buttonStyle(.plain)
                    .accessibilityAddTraits(chosen == story.id ? .isSelected : [])
                    .listRowBackground(chosen == story.id ? Color.primary.opacity(0.08) : Color.clear)
                    .swipeActions { Button(model.tr("save_story"), systemImage: model.isSaved(story) ? "bookmark.slash" : "bookmark") { Task { await model.toggleSaved(story) } }.tint(.indigo) }
            }
            if !model.stories.isEmpty {
                Text(model.tr("list_end", model.stories.count)).font(.hyle(13, relativeTo: .footnote)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity).padding(.vertical, 24).listRowSeparator(.hidden).listRowBackground(Color.clear)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(model.field)
        .overlay { if model.stories.isEmpty { Nothing(sheet: $sheet) } }
        .overlay(alignment: .top) { if model.refreshing { ProgressView(value: Double(model.landed), total: Double(max(1, model.total))) } }
        .refreshable { await model.refresh() }
        .modifier(Search(on: !beside))
        .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    }
}

/// The system's search field, where the list has the screen to itself.
private struct Search: ViewModifier {
    @EnvironmentObject private var model: Model
    let on: Bool
    func body(content: Content) -> some View {
        if on { content.searchable(text: $model.query, prompt: model.tr("list_search")) } else { content }
    }
}

/// Beside a story the system draws its field over the title, so the list brings its own.
private struct SearchField: View {
    @EnvironmentObject private var model: Model
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField(model.tr("list_search"), text: $model.query).font(.hyle(16)).autocorrectionDisabled().submitLabel(.search).accessibilityIdentifier("search")
            if !model.query.isEmpty {
                Button { model.query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }.buttonStyle(.plain).accessibilityLabel(model.tr("list_clear"))
            }
        }
        .frame(minHeight: 44)
        .overlay(alignment: .bottom) { Rectangle().fill(.quaternary).frame(height: 1) }
    }
}

/// Nothing to list, and what to do about it.
private struct Nothing: View {
    @EnvironmentObject private var model: Model
    @Binding var sheet: MainView.Sheet?

    var body: some View {
        VStack(spacing: 16) {
            if model.sources.isEmpty {
                words(model.tr("onboarding_headline"), model.tr("first_body"))
                Button(model.tr("quick_setup_five")) { Task { await model.quickSetup() } }.buttonStyle(.borderedProminent).foregroundStyle(model.field)
                Button(model.tr("onboarding_choose_sources")) { sheet = .sources }.buttonStyle(.bordered)
            } else if model.held > 0 {
                words(model.query.isEmpty ? model.tr("empty_filter_title") : model.tr("empty_no_results"), "")
                Button(model.tr("list_show_all_click")) { model.clearFilter() }.buttonStyle(.bordered)
            } else if model.refreshing {
                words(model.tr("onboarding_loading"), "")
            } else if model.offline {
                words(model.tr("reading_offline"), model.tr("offline_on"))
                Button(model.tr("offline_turn_off")) { model.set(offline: false) }.buttonStyle(.bordered)
            } else {
                let silent = model.lastResult.map { $0.failed == $0.tried } ?? false
                words(silent ? model.tr("empty_unreachable_title") : model.tr("empty_quiet_title"), silent ? model.tr("empty_unreachable_body") : "")
                Button(model.tr("list_fetch_now")) { Task { await model.refresh() } }.buttonStyle(.bordered)
            }
        }
        .padding(32)
    }
    @ViewBuilder private func words(_ title: String, _ body: String) -> some View {
        Text(title).font(.hyle(24, bold: true, relativeTo: .title2)).multilineTextAlignment(.center)
        if !body.isEmpty { Text(body).font(.hyle(16)).foregroundStyle(.secondary).multilineTextAlignment(.center) }
    }
}

private struct TopicChips: View {
    @EnvironmentObject private var model: Model
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Chip(label: model.tr("list_unread"), on: model.unreadOnly) { model.unreadOnly.toggle() }
                ForEach(model.topics, id: \.self) { topic in
                    Chip(label: model.topicName(topic), swatch: Model.color(topic), on: model.topic == topic) { model.topic = model.topic == topic ? "" : topic }
                }
            }
        }
    }
}

struct Chip: View {
    @EnvironmentObject private var model: Model
    let label: String
    var swatch: Color?
    let on: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let swatch { Circle().fill(swatch).overlay(Circle().stroke(.secondary, lineWidth: 0.5)).frame(width: 9, height: 9) }
                Text(label).font(.hyle(15, relativeTo: .subheadline)).foregroundStyle(on ? model.field : Color.primary)
            }
            .padding(.horizontal, 12).frame(minHeight: 34)
            .background(Capsule().fill(on ? Color.primary : Color.clear))
            .overlay(Capsule().stroke(Color.primary.opacity(on ? 1 : 0.25)))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// What flowed today by topic, and under each stretch how much of it was read.
struct FlowBar: View {
    @EnvironmentObject private var model: Model
    let flow: [Flow]
    var body: some View {
        let flowed = flow.reduce(0) { $0 + $1.flowed }, opened = flow.reduce(0) { $0 + $1.opened }
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { space in
                let whole = Double(space.size.width) - Double(flow.count - 1)
                HStack(alignment: .top, spacing: 1) {
                    ForEach(flow) { t in
                        let width: Double = max(0, whole * Double(t.flowed) / Double(max(1, flowed)))
                        VStack(alignment: .leading, spacing: 2) {
                            Model.color(t.topic).frame(width: width, height: 10)
                            Color.primary.frame(width: width * Double(t.opened) / Double(max(1, t.flowed)), height: 3)
                        }
                    }
                }
            }
            .frame(height: 15)
            Text(model.tr("flow_today", flowed, opened)).font(.hyle(13, relativeTo: .footnote)).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.tr("loom_strip_open") + ". " + model.tr("flow_today", flowed, opened))
        .accessibilityAddTraits(.isButton)
    }
}

struct StoryRow: View {
    @EnvironmentObject private var model: Model
    let story: Story
    // The system's colours by name: `.primary` turns white in a chosen row, for a dark highlight that this list does not use.
    private let ink = Color(UIColor.label)
    private let dim = Color(UIColor.secondaryLabel)
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Circle().fill(Model.color(story.topic)).overlay(Circle().stroke(dim, lineWidth: 0.5)).frame(width: 9, height: 9).accessibilityHidden(true)
                    Text("\(story.sourceTitle) · \(story.date.formatted(.relative(presentation: .numeric, unitsStyle: .narrow))) · \(model.topicName(story.topic))").lineLimit(1)
                    if model.isSaved(story) { Image(systemName: "bookmark.fill").accessibilityLabel(model.tr("saved_title")) }
                }
                .font(.hyle(12, relativeTo: .caption)).foregroundStyle(dim)
                Text(story.title).font(.headline(19)).foregroundStyle(story.read ? dim : ink)
                if !story.read, !story.summary.isEmpty { Text(story.summary).font(.hyle(14, relativeTo: .subheadline)).foregroundStyle(dim).lineLimit(2) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if model.shows(story.image) { Picture(address: story.image).frame(width: 76, height: 76).clipped() }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
        .accessibilityValue(story.read ? model.tr("list_read") : "")
    }
}

/// A picture. Shown only where `model.shows` says that it may be asked for.
struct Picture: View {
    let address: String
    var body: some View {
        Group {
            #if DEBUG
            if address == "https://one.example/harbour.jpg" { FixturePicture() } else { photograph }
            #else
            photograph
            #endif
        }
        .accessibilityHidden(true)
    }
    private var photograph: some View { AsyncImage(url: URL(string: address)) { $0.resizable().scaledToFill() } placeholder: { Color.primary.opacity(0.05) } }
}
