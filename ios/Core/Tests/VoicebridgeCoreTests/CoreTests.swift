import Foundation
import Testing
@testable import VoicebridgeCore

// Same cases as web/src/core.test.ts, read from the shared vectors file.
private let repoRoot = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()

private func load<T: Decodable>(_ type: T.Type, _ file: String) throws -> T {
    let data = try Data(contentsOf: repoRoot.appendingPathComponent("shared/\(file)"))
    return try JSONDecoder().decode(T.self, from: data)
}

private struct Vectors: Decodable {
    struct Fill: Decodable { let template: String; let vars: [String: String]; let expected: String }
    struct Trim: Decodable { let turns: [Turn]; let maxTurns: Int; let maxChars: Int; let expected: [Turn] }
    struct Cands: Decodable { let raw: String; let typed: String; let n: Int; let expected: [Option] }
    struct Hit: Decodable { let texts: [String]; let expected: String; let k: Int; let result: Bool }
    struct Keys: Decodable { let keysTyped: Int; let spoken: String; let saved: Int; let total: Int }
    struct VPath: Decodable { let tone: Tone; let hasPersonalVoice, cloudVoiceOn, online: Bool; let expected: String }
    struct Prosody: Decodable { let tone: Tone; let rate, pitch: Double }
    struct Top: Decodable { let saved: [String]; let counts: [String: Int]; let limit: Int; let expected: [String] }
    struct Summ: Decodable { let results: [EvalResult]; let expected: EvalSummary }
    struct Build: Decodable {
        struct Input: Decodable {
            let typed, partner: String; let turns: [Turn]; let profile: Profile; let phrases: [String]
            let scene, now: String?
            let learned: [Learned]?; let words: [String]?; let bank: [Learned]?
            var prompt: PromptInput {
                PromptInput(typed: typed, partner: partner, turns: turns, profile: profile, phrases: phrases,
                            scene: scene ?? "", now: now ?? "", learned: learned ?? [], words: words ?? [], bank: bank ?? [])
            }
        }
        let input: Input; let contains, notContains: [String]; let maxLength: Int?
    }
    let fillTemplate: [Fill]; let trimTurns: [Trim]; let candidateOptions: [Cands]; let hitAtK: [Hit]
    let keystrokeSavings: [Keys]; let voicePath: [VPath]; let toneProsody: [Prosody]
    struct Instr: Decodable { let structured: Bool; let contains, notContains: [String] }
    struct Reply: Decodable { let input: Build.Input; let contains, notContains: [String] }
    struct Parsed: Decodable { let sentences: [String]; let urgent: Bool }
    struct Parse: Decodable { let raw: String; let expected: Parsed? }
    struct Partial: Decodable { let raw: String; let expected: [String] }
    struct Cue: Decodable { let typed: String; let names: [String]; let expected: String? }
    struct SOpts: Decodable { let sentences: [String]; let typed: String; let n: Int; let expected: [Option] }
    let buildReplyPrompt: [Reply]; let parseSuggestions: [Parse]; let partialSentences: [Partial]
    let carerCue: [Cue]; let suggestionOptions: [SOpts]
    struct Pick: Decodable { let learned: [Learned]; let typed: String; let k: Int; let expected: [Learned] }
    struct Rec: Decodable { let learned: [Learned]; let typed, chosen: String; let max: Int; let expected: [Learned] }
    struct TilesP: Decodable { let input: Build.Input; let labels: [String]; let contains, notContains: [String] }
    struct EJ: Decodable { let text, expected: String }
    let examplesAsJSON: [EJ]
    let pickExamples: [Pick]; let recordLearned: [Rec]; let buildTilesPrompt: [TilesP]
    struct SyncCase: Decodable { let remoteExists: Bool; let remoteAt, localAt: Double; let dirty: Bool; let expected: String }
    struct CKW: Decodable { let words, expected: [String] }
    struct TileRef: Decodable { let id, label: String }
    struct MT: Decodable { let word: String; let tiles: [TileRef]; let expected: String? }
    struct WTI: Decodable { let word, expected: String }
    struct CD: Decodable { let word: String; let expected: Bool }
    struct BUP: Decodable { let template, partner, expected: String }
    struct UH: Decodable { let words: [String]; let expected: String; let result: Bool }
    let understandHit: [UH]
    struct GKW: Decodable { let words: [String]; let said: String; let expected: [String] }
    let groundedKeyWords: [GKW]
    let cleanKeyWords: [CKW]; let matchTile: [MT]; let wordTileId: [WTI]; let canDraw: [CD]; let buildUnderstandPrompt: [BUP]
    let topPhrases: [Top]; let summarizeEval: [Summ]; let buildPrompt: [Build]; let buildInstructions: [Instr]; let syncAction: [SyncCase]
}

private let v = try! load(Vectors.self, "vectors.json")
private let cfg: AppConfig = {
    let d = JSONDecoder(); d.keyDecodingStrategy = .convertFromSnakeCase
    return try! d.decode(AppConfig.self, from: Data(contentsOf: repoRoot.appendingPathComponent("shared/defaults.json")))
}()

@Test func fillTemplateCases() { for c in v.fillTemplate { #expect(fillTemplate(c.template, c.vars) == c.expected) } }

@Test func trimTurnsCases() {
    for c in v.trimTurns { #expect(trimTurns(c.turns, maxTurns: c.maxTurns, maxChars: c.maxChars) == c.expected) }
}

@Test func candidateOptionsCases() {
    for c in v.candidateOptions { #expect(candidateOptions(raw: c.raw, typed: c.typed, n: c.n) == c.expected) }
}

@Test func hitAtKCases() { for c in v.hitAtK { #expect(hitAtK(c.texts, expected: c.expected, k: c.k) == c.result) } }

@Test func keystrokeSavingsCases() {
    for c in v.keystrokeSavings {
        let r = keystrokeSavings(keysTyped: c.keysTyped, spoken: c.spoken)
        #expect(r.saved == c.saved && r.total == c.total, "\(c.spoken)")
    }
}

@Test func voicePathCases() {
    for c in v.voicePath {
        let r = voicePath(tone: c.tone, hasPersonalVoice: c.hasPersonalVoice, cloudVoiceOn: c.cloudVoiceOn, online: c.online)
        #expect(r.rawValue == c.expected)
    }
}

@Test func toneProsodyCases() {
    for c in v.toneProsody { let r = toneProsody(c.tone); #expect(r.rate == c.rate && r.pitch == c.pitch) }
}

@Test func topPhrasesCases() {
    for c in v.topPhrases { #expect(topPhrases(saved: c.saved, counts: c.counts, limit: c.limit) == c.expected) }
}

@Test func summarizeEvalCases() { for c in v.summarizeEval { #expect(summarizeEval(c.results) == c.expected) } }

@Test func buildPromptCases() {
    for c in v.buildPrompt {
        let p = buildPrompt(c.input.prompt, cfg)
        for s in c.contains { #expect(p.contains(s), "missing: \(s)") }
        for s in c.notContains { #expect(!p.contains(s), "unexpected: \(s)") }
        if let max = c.maxLength { #expect(p.unicodeScalars.count < max) }
    }
}

@Test func buildInstructionsCases() {
    for c in v.buildInstructions {
        let p = buildInstructions(cfg, structured: c.structured)
        for s in c.contains { #expect(p.contains(s), "missing: \(s)") }
        for s in c.notContains { #expect(!p.contains(s), "unexpected: \(s)") }
    }
}

@Test func syncActionCases() {
    for c in v.syncAction {
        let r = syncAction(remoteExists: c.remoteExists, remoteAt: c.remoteAt, localAt: c.localAt, dirty: c.dirty)
        #expect(r.rawValue == c.expected, "\(c)")
    }
}

@Test func buildReplyPromptCases() {
    for c in v.buildReplyPrompt {
        let p = buildReplyPrompt(c.input.prompt, cfg)
        for s in c.contains { #expect(p.contains(s), "missing: \(s)") }
        for s in c.notContains { #expect(!p.contains(s), "unexpected: \(s)") }
    }
}

@Test func parseSuggestionsCases() {
    for c in v.parseSuggestions {
        let r = parseSuggestions(c.raw)
        #expect(r?.sentences == c.expected?.sentences && r?.urgent == c.expected?.urgent, "\(c.raw)")
    }
}

@Test func partialSentencesCases() {
    for c in v.partialSentences { #expect(partialSentences(c.raw) == c.expected, "\(c.raw)") }
}

@Test func carerCueCases() {
    for c in v.carerCue { #expect(carerCue(c.typed, names: c.names) == c.expected, "\(c.typed)") }
}

@Test func suggestionOptionsCases() {
    for c in v.suggestionOptions { #expect(suggestionOptions(c.sentences, typed: c.typed, n: c.n) == c.expected) }
}

// iPhone-only (on-device tools): a suggestion may state a time or place only if a tool supplied it.
@Test func dropUnsupportedFactsCases() {
    let apt = ["I have an appointment.", "My appointment is at 1700 hours today.", "It's on Thursday at 3:00 pm."]
    // Calendar tool offered but never ran: invented times go, the plain sentence stays.
    #expect(dropUnsupportedFacts(apt, calendarOffered: true, calendarRan: false, placeOffered: false, placeRan: false)
            == ["I have an appointment."])
    // The tool ran: its facts may be used.
    #expect(dropUnsupportedFacts(apt, calendarOffered: true, calendarRan: true, placeOffered: false, placeRan: false) == apt)
    // No calendar words typed: ordinary sentences with times are the user's own words.
    #expect(dropUnsupportedFacts(["See you at 3 pm."], calendarOffered: false, calendarRan: false, placeOffered: false, placeRan: false)
            == ["See you at 3 pm."])
    // Place tool offered but never ran: "I'm at …" is a guess.
    let whr = ["Where am I?", "I am at home in Chennai.", "I'm in the hospital."]
    #expect(dropUnsupportedFacts(whr, calendarOffered: false, calendarRan: false, placeOffered: true, placeRan: false)
            == ["Where am I?"])
    #expect(dropUnsupportedFacts(whr, calendarOffered: false, calendarRan: false, placeOffered: true, placeRan: true) == whr)
    // Weekday and month names count as calendar facts; "tomorrow" alone does not.
    #expect(dropUnsupportedFacts(["Is it tomorrow?", "It is on Monday.", "26 November."],
                                 calendarOffered: true, calendarRan: false, placeOffered: false, placeRan: false)
            == ["Is it tomorrow?"])
}

@Test func pickExamplesCases() {
    for c in v.pickExamples { #expect(pickExamples(c.learned, typed: c.typed, k: c.k) == c.expected) }
}

@Test func recordLearnedCases() {
    for c in v.recordLearned { #expect(recordLearned(c.learned, typed: c.typed, chosen: c.chosen, max: c.max) == c.expected) }
}

@Test func buildTilesPromptCases() {
    for c in v.buildTilesPrompt {
        let p = buildTilesPrompt(c.input.prompt, labels: c.labels, config: cfg)
        for s in c.contains { #expect(p.contains(s), "missing: \(s)") }
        for s in c.notContains { #expect(!p.contains(s), "unexpected: \(s)") }
    }
}

@Test func examplesAsJSONCases() { for c in v.examplesAsJSON { #expect(examplesAsJSON(c.text) == c.expected) } }

@Test func addFactCases() {
    let fact = "Appointment with Dr. Rao, Thursday 26 November, 3:00 pm."
    // The model left the real event out: it goes in second, after the plain sentence, within the limit.
    #expect(addFact(["When is my appointment?", "What time is my appointment?", "Is it soon?"], fact: fact, key: "Thursday", max: 3)
            == ["When is my appointment?", fact, "What time is my appointment?"])
    // Already there (any case): unchanged.
    #expect(addFact(["When is it?", "It's on thursday at 3."], fact: fact, key: "Thursday", max: 3) == ["When is it?", "It's on thursday at 3."])
    // No suggestions at all: the fact alone.
    #expect(addFact([], fact: fact, key: "Thursday", max: 3) == [fact])
    // A duplicate of the fact isn't added twice.
    #expect(addFact(["Where am I?"], fact: "I'm at City Hospital.", key: "City Hospital", max: 3) == ["Where am I?", "I'm at City Hospital."])
}

@Test func understandCases() {
    for c in v.groundedKeyWords { #expect(groundedKeyWords(c.words, said: c.said) == c.expected, "\(c.words)") }
    for c in v.understandHit { #expect(understandHit(c.words, expected: c.expected) == c.result, "\(c.words)") }
    for c in v.cleanKeyWords { #expect(cleanKeyWords(c.words) == c.expected, "\(c.words)") }
    for c in v.matchTile { #expect(matchTile(c.word, tiles: c.tiles.map { ($0.id, $0.label) }) == c.expected, "\(c.word)") }
    for c in v.wordTileId { #expect(wordTileId(c.word) == c.expected, "\(c.word)") }
    for c in v.canDraw { #expect(canDraw(c.word) == c.expected, "\(c.word)") }
    for c in v.buildUnderstandPrompt {
        var config = cfg
        config.understandTemplate = c.template
        #expect(buildUnderstandPrompt(c.partner, config) == c.expected)
    }
    #expect(cfg.understandTemplate.contains("{{partner}}"))
}
