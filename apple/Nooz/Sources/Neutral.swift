import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// A plainer wording from Apple's own model on the device (iOS 26, with Apple Intelligence on).
/// Nothing leaves the device, and what comes back is checked before it is shown: see `Model.rewrite`.
enum Neutral {
    /// Asked away from the main thread: the answer comes from another process, which may be busy.
    static func canRewrite() async -> Bool {
        #if DEBUG
        if Fixtures.on { return true }
        #endif
        return isAvailable
    }

    private static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) { return SystemLanguageModel.default.isAvailable }
        #endif
        return false
    }

    // The Android app's own wording (PromptTemplates.kt).
    private static let instructions = "You neutralize loaded language in news sentences. Replace only the specified phrase with a plain, neutral wording. "
        + "Never add, drop, or change any fact, number, named entity, or negation. Output only the rewritten sentence."

    static func rewrite(_ sentence: String, phrase: String) async -> String? {
        #if DEBUG
        if Fixtures.on, let plain = Fixtures.rewrites[phrase] { return sentence.replacingOccurrences(of: phrase, with: plain) }
        #endif
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), isAvailable {
            // News is about hard things, and this only rewords what the reader already has in front of them.
            let session = LanguageModelSession(model: SystemLanguageModel(guardrails: .permissiveContentTransformations), instructions: instructions)
            let prompt = "Sentence:\n\(sentence)\n\nRewrite ONLY the phrase \"\(phrase)\" to remove its charge, keeping every fact, number, name, and negation identical. Return the full sentence, nothing else."
            guard let answer = try? await session.respond(to: prompt, options: GenerationOptions(sampling: .greedy)) else { return nil }
            let text = answer.content.trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? nil : text
        }
        #endif
        return nil
    }
}
