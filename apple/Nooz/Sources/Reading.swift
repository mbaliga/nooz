import NoozKit
import SwiftUI
import UIKit

/// A paragraph as UIKit sets it, which is what lets a mark have a line of its own colour,
/// be pressed, and leave the system's own selection and its menu to work on every word.
struct Passage: UIViewRepresentable {
    let text: String
    let marks: [Mark]
    let font: UIFont
    let spacing: CGFloat
    /// What the menu over a chosen word calls the dictionary, or nil when there is none.
    let define: ((String) -> String)?
    let press: (Mark) -> Void
    let look: (String) -> Void
    let describe: (Mark) -> String

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isEditable = false
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.delegate = context.coordinator
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped))
        tap.delegate = context.coordinator
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.passage = self
        let style = NSMutableParagraphStyle()
        style.lineSpacing = spacing
        style.alignment = .natural
        let set = NSMutableAttributedString(string: text, attributes: [.font: font, .foregroundColor: UIColor.label, .paragraphStyle: style])
        for mark in marks where mark.end <= set.length {
            set.addAttributes([.underlineStyle: NSUnderlineStyle.thick.rawValue, .underlineColor: Model.mark], range: NSRange(location: mark.start, length: mark.end - mark.start))
        }
        // Compared with what was given, not with what UIKit made of it, which is never quite the same.
        if context.coordinator.given != set { context.coordinator.given = set; context.coordinator.heights = [:]; view.attributedText = set }
        // A finger can be put on a word; for VoiceOver each mark is an action instead.
        view.accessibilityCustomActions = marks.map { mark in
            UIAccessibilityCustomAction(name: describe(mark)) { _ in press(mark); return true }
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        // Measured once for each width: measuring makes a text view lay itself out again, which asks for its size again.
        if let known = context.coordinator.heights[width] { return CGSize(width: width, height: known) }
        let height = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        context.coordinator.heights[width] = height
        return CGSize(width: width, height: height)
    }

    final class Coordinator: NSObject, UITextViewDelegate, UIGestureRecognizerDelegate {
        var passage: Passage?
        var given: NSAttributedString?
        var heights: [CGFloat: CGFloat] = [:]

        @objc func tapped(_ tap: UITapGestureRecognizer) {
            guard let passage, let view = tap.view as? UITextView else { return }
            let point = tap.location(in: view)
            for mark in passage.marks {
                guard let from = view.position(from: view.beginningOfDocument, offset: mark.start), let to = view.position(from: from, offset: mark.end - mark.start),
                      let range = view.textRange(from: from, to: to) else { continue }
                // A line of text is thinner than a finger.
                if view.selectionRects(for: range).contains(where: { $0.rect.insetBy(dx: -6, dy: -8).contains(point) }) { passage.press(mark); return }
            }
        }
        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

        func textView(_ view: UITextView, editMenuForTextIn range: NSRange, suggestedActions: [UIMenuElement]) -> UIMenu? {
            guard let passage, let name = passage.define, let all = view.text, let chosen = Range(range, in: all) else { return nil }
            let word = all[chosen].trimmingCharacters(in: CharacterSet.letters.inverted)
            guard word.count > 1, !word.contains(where: \.isWhitespace) else { return nil }
            return UIMenu(children: [UIAction(title: name(word)) { _ in passage.look(word) }] + suggestedActions)
        }
    }
}

/// What a page of an article can be asked about itself.
enum Question: Identifiable, Hashable {
    case marks, mark(Mark), word(String)
    var id: Self { self }
}

/// All the marks of an article, one of them, or what a word means.
struct AnswerView: View {
    @EnvironmentObject private var model: Model
    @Environment(\.dismiss) private var dismiss
    let question: Question
    let marks: [Mark]
    let paragraphs: [String]

    @State private var chosen: Mark?    // from the list
    @State private var meaning: Meaning?
    @State private var looked = false
    @State private var canRewrite = false
    @State private var height = PresentationDetent.medium
    @State private var rewriting = false
    @State private var rewrite: (from: String, to: String?)?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch question {
                    case .marks: if let chosen { about(chosen) } else { list }
                    case let .mark(mark): about(mark)
                    case let .word(word): defined(word)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24).padding(.bottom, 24)
            }
            .background(model.field)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(model.tr("onboarding_done")) { dismiss() } } }
        }
        .presentationDetents([.medium, .large], selection: $height)
        .task { canRewrite = await Neutral.canRewrite() }
    }

    @ViewBuilder private var list: some View {
        title(model.tr("lens_marks"))
        ForEach(marks) { mark in
            Button { chosen = mark } label: {
                HStack(alignment: .firstTextBaseline) {
                    Text(mark.text).font(.hyle(17))
                    Spacer()
                    Text(model.tr("lens_" + mark.category)).font(.hyle(13, relativeTo: .footnote)).foregroundStyle(.secondary)
                }
                .frame(minHeight: 40).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder private func about(_ mark: Mark) -> some View {
        title(model.tr("reader_quote", mark.text))
        Text(model.tr("lens_" + mark.category)).font(.hyle(17))
        Text(model.tr("lens_opinion")).font(.hyle(14, relativeTo: .subheadline)).foregroundStyle(.secondary)
        if let rewrite {
            if let to = rewrite.to {
                Text(model.tr("defuse_original")).font(.hyle(13, relativeTo: .footnote)).foregroundStyle(.secondary).padding(.top, 8)
                Text(rewrite.from).font(model.readingFont(17))
                Text(model.tr("defuse_proposed") + " · " + model.tr("provenance_on_device")).font(.hyle(13, relativeTo: .footnote)).foregroundStyle(.secondary).padding(.top, 8)
                Text(to).font(model.readingFont(17))
            } else {
                Text(model.tr("lens_no_rewrite")).font(.hyle(15)).foregroundStyle(.secondary).padding(.top, 8)
            }
        } else if canRewrite {
            Button { Task { rewriting = true; rewrite = await model.rewrite(mark, in: paragraphs[mark.paragraph]); rewriting = false; if rewrite?.to != nil { height = .large } } } label: {
                if rewriting { ProgressView() } else { Text(model.tr("defuse_suggest")) }
            }
            .buttonStyle(.bordered).disabled(rewriting).padding(.top, 8)
        }
        Button(model.tr("lens_silence")) {
            Task {
                if mark.category == "custom" { await model.removeTerm(mark.term) } else { await model.silence(mark.term, true) }
                dismiss()
            }
        }
        .buttonStyle(.bordered).padding(.top, 8)
    }

    @ViewBuilder private func defined(_ word: String) -> some View {
        title(meaning?.word ?? word)
            .task { meaning = await model.define(word); looked = true }
        if let meaning {
            ForEach(Array(meaning.senses.enumerated()), id: \.offset) { _, sense in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    if sense.number > 0 { Text("\(sense.number).").font(.hyle(16, bold: true)).frame(minWidth: 18, alignment: .leading) }
                    Text(sense.text).font(.hyle(16)).italic(sense.synonyms).foregroundStyle(sense.synonyms ? .secondary : .primary).textSelection(.enabled)
                }
                .padding(.top, sense.group ? 12 : 0)
            }
            if let name = model.dictionary?.name { Text(name).font(.hyle(12, relativeTo: .caption)).foregroundStyle(.secondary) }
        } else if looked {
            Text(model.tr("lens_no_definition")).font(.hyle(16)).foregroundStyle(.secondary)
        }
    }

    private func title(_ words: String) -> some View { Text(words).font(.headline(28)).accessibilityAddTraits(.isHeader) }
}

/// The words the lens marks: the shipped ones, each of which can be silenced, and the reader's own.
struct WordsView: View {
    @EnvironmentObject private var model: Model
    @State private var query = ""
    @State private var word = ""
    var body: some View {
        List {
            Section(model.tr("word_list_custom")) {
                HStack {
                    TextField(model.tr("word_list_add_hint"), text: $word).textInputAutocapitalization(.never).autocorrectionDisabled().onSubmit(add)
                    Button(model.tr("sources_add_button"), action: add).disabled(word.trimmingCharacters(in: .whitespaces).isEmpty).accessibilityLabel(model.tr("word_list_add"))
                }
                ForEach(model.lensOwn.filter(matches), id: \.self) { Text($0) }
                    .onDelete { places in let gone = places.map { model.lensOwn.filter(matches)[$0] }; Task { for t in gone { await model.removeTerm(t) } } }
            }
            ForEach(model.lexicon) { list in
                let found = list.terms.filter(matches)
                if !found.isEmpty {
                    Section(model.tr("lens_" + list.key)) {
                        ForEach(found, id: \.self) { term in
                            Toggle(term, isOn: Binding(get: { !model.lensOff.contains(term) }, set: { on in Task { await model.silence(term, !on) } }))
                        }
                    }
                }
            }
        }
        .searchable(text: $query, prompt: model.tr("word_list_search"))
        .navigationTitle(model.tr("settings_word_list"))
        .navigationBarTitleDisplayMode(.inline)
    }
    private func matches(_ term: String) -> Bool { query.isEmpty || term.localizedCaseInsensitiveContains(query) }
    private func add() {
        let typed = word
        guard !typed.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        word = ""
        Task { await model.addTerm(typed) }
    }
}
