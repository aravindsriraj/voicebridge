import FirebaseAILogic
import Foundation
import FoundationModels
import VoicebridgeCore

enum Source: String, Codable, Sendable { case onDevice = "on-device", cloud, error }

struct SuggestResult: Sendable {
    var options: [Option]
    var source: Source
    var ms: Int
    var urgent = false
    var error: String?
}

/// Structured suggestions: the same shape as the web's JSON Schema `{sentences, urgent}`.
@Generable(description: "Full sentences the person means")
struct Suggestions {
    @Guide(description: "3 different sentences, plainest first", .count(3))
    var sentences: [String]
    @Guide(description: "true only for pain, breathing, falls or emergencies")
    var urgent: Bool
}

/// Help me understand: the other person's line as key words and one plain sentence (same shape as the web's schema).
@Generable(description: "What the other person said, made easy to follow")
struct Understanding {
    @Guide(description: "The same message as one short, plain sentence")
    var simple: String
    @Guide(description: "2 to 4 key words: who, what, when, where", .maximumCount(4))
    var words: [String]
}

struct Understood: Equatable, Sendable {
    var to: String
    var simple: String
    var words: [String]
    var source: Source
}

/// Sentence suggestions. On-device (Apple Foundation Models) always first; the cloud model is only
/// added as a fallback when the user switched cloud suggestions on.
final class Suggester: Sendable {
    let config: AppConfig
    let cloudAllowed: Bool
    /// Best quality: Gemini in the cloud first, the on-device model as the backup.
    let cloudFirst: Bool
    private static let onDeviceModelVersion = "apple-foundation-models-system-language-model"

    init(config: AppConfig, cloudAllowed: Bool, cloudFirst: Bool = false) {
        self.config = config
        self.cloudAllowed = cloudAllowed
        self.cloudFirst = cloudFirst
    }

    /// Never throws: on any failure the literal typed text is still offered.
    /// `onPartial` receives tiles for sentences already finished while the answer streams in.
    func suggest(_ input: PromptInput, reply: Bool = false, tools: [any FoundationModels.Tool] = [], prompt custom: String? = nil, onPartial: @escaping @MainActor @Sendable ([Option]) -> Void = { _ in }) async -> SuggestResult {
        let start = Date()
        let ms = { Int(Date().timeIntervalSince(start) * 1000) }
        do {
            let ai = FirebaseAI.firebaseAI(backend: .agentPlatform(location: "global"), useLimitedUseAppCheckTokens: true)
            // Rewriting the user's own text is a content transformation; the default guardrails
            // reject ordinary care/medical phrases ("May contain unsafe content").
            let system = FirebaseAI.SystemLanguageModel(guardrails: .permissiveContentTransformations)
            // New session per call: single-turn, context is packed into the prompt by buildPrompt.
            // Fixed rules + examples as session instructions (Apple's recommended split); the prompt
            // carries only the dynamic part.
            let structured = config.structuredOutput
            // Tool rules go in only when tools are registered: without tools, this wording made the model
            // pad sentences 2-3 with profile facts (eval/README.md).
            let instructions = buildInstructions(config, structured: structured) + (tools.isEmpty ? "" : Self.toolRules)
                + (input.now.contains("Upcoming:") ? Self.calendarRule : "")
                + (input.now.contains("Here:") ? Self.placeRule : "")
            let gemini = ai.geminiModel(name: config.cloudModel)
            let model: any LanguageModelProvider = !cloudAllowed ? system
                : cloudFirst ? HybridModel(primary: gemini, secondary: system)
                : HybridModel(primary: system, secondary: gemini)
            let session = tools.isEmpty
                ? ai.generativeModelSession(model: model, instructions: instructions)
                : ai.generativeModelSession(model: model, tools: tools, instructions: instructions)
            // Low temperature: steadier, more literal expansions (the first line should be the plainest).
            let options: some GenerationOptionsRepresentable = .hybrid(
                gemini: GenerationConfig(temperature: 0.4),
                foundationModels: FirebaseAI.GenerationOptions(temperature: 0.3))
            let prompt = custom ?? (reply ? buildReplyPrompt(input, config) : buildPrompt(input, config))
            let n = config.candidateCount
            guard structured else {
                let response = try await session.respond(to: prompt, options: options)
                return SuggestResult(options: candidateOptions(raw: response.content, typed: input.typed, n: n),
                                     source: Self.source(response.rawResponse), ms: ms())
            }
            // Streamed: each snapshot holds the sentences so far; the last one may still be mid-word.
            var sentences: [String] = []
            var urgent = false
            var source: Source = .onDevice
            for try await snap in session.streamResponse(to: prompt, generating: Suggestions.self,
                                                                   includeSchemaInPrompt: false, options: options) {
                source = Self.source(snap.rawResponse)
                sentences = snap.content.sentences ?? []
                urgent = snap.content.urgent ?? false
                if sentences.count > 1 { await onPartial(suggestionOptions(Array(sentences.dropLast()), typed: input.typed, n: n)) }
            }
            return SuggestResult(options: suggestionOptions(sentences, typed: input.typed, n: n),
                                 source: source, ms: ms(), urgent: urgent)
        } catch {
            return SuggestResult(
                options: candidateOptions(raw: "", typed: input.typed, n: config.candidateCount),
                source: .error, ms: ms(), error: String(describing: error))
        }
    }

    /// Help me understand. Its own prompt (replies stay unchanged), same Private / Balanced / Best quality routing.
    func understand(_ partner: String) async -> Understood? {
        do {
            let ai = FirebaseAI.firebaseAI(backend: .agentPlatform(location: "global"), useLimitedUseAppCheckTokens: true)
            let system = FirebaseAI.SystemLanguageModel(guardrails: .permissiveContentTransformations)
            let gemini = ai.geminiModel(name: config.cloudModel)
            let model: any LanguageModelProvider = !cloudAllowed ? system
                : cloudFirst ? HybridModel(primary: gemini, secondary: system)
                : HybridModel(primary: system, secondary: gemini)
            let session = ai.generativeModelSession(model: model)
            let options: some GenerationOptionsRepresentable = .hybrid(
                gemini: GenerationConfig(temperature: 0.2),
                foundationModels: FirebaseAI.GenerationOptions(temperature: 0.2))
            let r = try await session.respond(to: buildUnderstandPrompt(partner, config), generating: Understanding.self,
                                              includeSchemaInPrompt: true, options: options)
            let words = groundedKeyWords(cleanKeyWords(r.content.words), said: partner)
            let simple = r.content.simple.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !simple.isEmpty || !words.isEmpty else { return nil }
            return Understood(to: partner, simple: simple, words: words, source: Self.source(r.rawResponse))
        } catch {
            print("understand failed:", error)
            return nil
        }
    }

    private static let toolRules = """

Tools:
- The first sentence never uses details from tools.
- Sentences 2 and 3 may use the real place from whereAmI when their words point there.
- Never guess where they are: call the tool.
"""

    private static let calendarRule = """

Calendar:
- The first sentence never adds details. Sentences 2 and 3 may use the events after "Upcoming:" when their words point there, e.g. "apt" → the real appointment day and time. Use only those details, never others.
"""

    private static let placeRule = """

Place:
- The first sentence never adds details. Sentences 2 and 3 may use the place after "Here:" when their words point there, e.g. "whr am i" → "I'm at <that place>." Use only that place, never another.
"""

    private static func source(_ r: GenerateContentResponse) -> Source {
        r.modelVersion == onDeviceModelVersion ? .onDevice : .cloud
    }

    /// Plain-language on-device status for onboarding and the status badge.
    static var onDeviceStatus: (available: Bool, reason: String) {
        switch FirebaseAI.SystemLanguageModel.default.availability {
        case .available: (true, "On-device AI is ready")
        case .unavailable(.deviceNotEligible): (false, "this iPhone doesn't support Apple Intelligence")
        case .unavailable(.appleIntelligenceNotEnabled): (false, "Apple Intelligence is turned off in Settings")
        case .unavailable(.modelNotReady): (false, "the on-device model is still downloading")
        case .unavailable: (false, "the on-device model isn't available")
        }
    }
}
