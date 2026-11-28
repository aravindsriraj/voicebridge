// Pure logic shared (by behaviour) with web/src/core.ts.
// Both are tested against shared/vectors.json; change them together.
import Foundation

public enum Speaker: String, Codable, Sendable { case me, them }

public struct Turn: Codable, Equatable, Sendable {
    public var speaker: Speaker
    public var text: String
    public init(_ speaker: Speaker, _ text: String) { self.speaker = speaker; self.text = text }
}

public struct Profile: Codable, Equatable, Sendable {
    public var name, people, places, style: String
    public init(name: String = "", people: String = "", places: String = "", style: String = "") {
        self.name = name; self.people = people; self.places = places; self.style = style
    }
    public static let empty = Profile()
}

public enum Tone: String, Codable, CaseIterable, Sendable { case neutral, warm, urgent, joking }

/// Decode from shared/defaults.json with `.convertFromSnakeCase`.
public struct AppConfig: Codable, Equatable, Sendable {
    public var instructions: String
    public var promptTemplate: String
    public var candidateCount, contextTurns, maxContextChars: Int
    public var cloudModel, ttsModel, ttsVoice: String
    public var debounceMs: Int
    public var replyTemplate: String
    public var structuredOutput: Bool
    public var tilesTemplate: String
    public var imageModel: String
    public var understandTemplate: String
}

/// Something they typed and the sentence they then chose to speak ("sounds like me").
public struct Learned: Codable, Equatable, Sendable {
    public var typed, chosen: String
    public init(typed: String, chosen: String) { self.typed = typed; self.chosen = chosen }
}

public struct PromptInput: Sendable {
    public var typed, partner: String
    public var turns: [Turn]
    public var profile: Profile
    public var phrases: [String]
    /// What a photo showed (Look), already read into text.
    public var scene: String
    /// Current date and time, e.g. "Tuesday 24 November 2026, 3:40 pm".
    public var now: String
    /// Their own past typed→chosen pairs; the closest few become examples.
    public var learned: [Learned]
    /// Labels of their personal picture tiles.
    public var words: [String]
    /// Built-in example bank (shared/examples.json); the closest two are shown with the request.
    public var bank: [Learned]
    public init(typed: String, partner: String = "", turns: [Turn] = [], profile: Profile = .empty, phrases: [String] = [],
                scene: String = "", now: String = "", learned: [Learned] = [], words: [String] = [], bank: [Learned] = []) {
        self.typed = typed; self.partner = partner; self.turns = turns; self.profile = profile; self.phrases = phrases
        self.scene = scene; self.now = now; self.learned = learned; self.words = words; self.bank = bank
    }
}

public struct Option: Codable, Equatable, Hashable, Sendable {
    public var text: String
    public var literal: Bool
    public init(text: String, literal: Bool) { self.text = text; self.literal = literal }
}

public enum VoicePath: String, Sendable { case local, localTone, cloud }

public struct EvalResult: Codable, Sendable {
    public var hit: Bool, ms: Int, source: String, typedKeys: Int, expected: String
    public init(hit: Bool, ms: Int, source: String, typedKeys: Int, expected: String) {
        self.hit = hit; self.ms = ms; self.source = source; self.typedKeys = typedKeys; self.expected = expected
    }
}

public struct EvalSummary: Codable, Equatable, Sendable {
    public var n: Int
    public var hitRate, avgMs, savedPct, onDevicePct: Double
}

/// Length in Unicode code points (matches JS `[...s].length`).
private func len(_ s: String) -> Int { s.unicodeScalars.count }
private func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

public func fillTemplate(_ template: String, _ vars: [String: String]) -> String {
    template.replacing(/\{\{(\w+)\}\}/) { m in vars[String(m.1)] ?? String(m.0) }
}

public func trimTurns(_ turns: [Turn], maxTurns: Int, maxChars: Int) -> [Turn] {
    var kept = Array(turns.suffix(maxTurns))
    while kept.count > 1 && kept.reduce(0, { $0 + len($1.text) }) > maxChars { kept.removeFirst() }
    if kept.count == 1 && len(kept[0].text) > maxChars {
        kept[0].text = String(String.UnicodeScalarView(kept[0].text.unicodeScalars.suffix(maxChars)))
    }
    return kept
}

private func head(_ s: String, _ n: Int) -> String { String(String.UnicodeScalarView(s.unicodeScalars.prefix(n))) }
private func tail(_ s: String, _ n: Int) -> String { String(String.UnicodeScalarView(s.unicodeScalars.suffix(n))) }

public func buildPrompt(_ input: PromptInput, _ cfg: AppConfig) -> String { fillPrompt(cfg.promptTemplate, input, cfg) }

/// Replies to what the other person just said, before anything is typed.
public func buildReplyPrompt(_ input: PromptInput, _ cfg: AppConfig) -> String { fillPrompt(cfg.replyTemplate, input, cfg) }

/// Sentences from tapped picture tiles, in order.
public func buildTilesPrompt(_ input: PromptInput, labels: [String], config cfg: AppConfig) -> String {
    let tiles = labels.prefix(12).map { head(trim($0), 30) }.joined(separator: ", ")
    var i = input; i.typed = ""; i.learned = []; i.bank = []
    return fillPrompt(cfg.tilesTemplate, i, cfg, extra: ["tiles": tiles])
}

private func tokens(_ s: String) -> [String] {
    s.lowercased().split { c in !(c.isLetter || c.isNumber) }.map(String.init)
}

/// The k past pairs most like what they're typing now: whole words shared first, then shared prefixes, then newest.
public func pickExamples(_ learned: [Learned], typed: String, k: Int) -> [Learned] {
    let now = tokens(typed)
    if now.isEmpty { return [] }
    func related(_ t: String, _ u: String) -> Bool { len(t) >= 2 && len(u) >= 2 && (t.hasPrefix(u) || u.hasPrefix(t)) }
    func score(_ pair: Learned) -> Int {
        var n = 0
        for t in tokens(pair.typed) {
            if now.contains(t) { n += 10 } else if now.contains(where: { related(t, $0) }) { n += 1 }
        }
        return n
    }
    let scored: [(pair: Learned, i: Int, score: Int)] = learned.enumerated().map { ($0.element, $0.offset, score($0.element)) }
    let kept = scored.filter { $0.score > 0 }.sorted { $0.score != $1.score ? $0.score > $1.score : $0.i < $1.i }
    return kept.prefix(k).map { $0.pair }
}

/// Adds a typed→chosen pair at the front (replacing the same typing), capped; skips empty or unexpanded ones.
public func recordLearned(_ learned: [Learned], typed: String, chosen: String, max: Int) -> [Learned] {
    let t = trim(typed), c = trim(chosen)
    if t.isEmpty || c.isEmpty || normalize(t) == normalize(c) { return learned }
    let rest = learned.filter { normalize($0.typed) != normalize(t) }
    return Array(([Learned(typed: head(t, 40), chosen: head(c, 120))] + rest).prefix(max))
}

private func fillPrompt(_ template: String, _ input: PromptInput, _ cfg: AppConfig, extra: [String: String] = [:]) -> String {
    // Every field is capped; conversation turns get whatever budget is left, so the prompt stays bounded.
    let p = input.profile
    let profileLines = [("Name", p.name), ("People", p.people), ("Places", p.places), ("Style", p.style)]
        .filter { !trim($0.1).isEmpty }
        .map { "\($0.0): \(head(trim($0.1), 150))" }
        .joined(separator: "\n")
    let words = input.words.prefix(10).map { head(trim($0), 30) }.filter { !$0.isEmpty }.joined(separator: "; ")
    let profile = [profileLines, words.isEmpty ? "" : "Their words: \(words)"].filter { !$0.isEmpty }.joined(separator: "\n")
    func pair(_ p: Learned) -> String { "\"\(p.typed)\" → \"\(p.chosen)\"" }
    let theirs = pickExamples(input.learned, typed: input.typed, k: 3)
    let similar = pickExamples(input.bank.filter { b in !theirs.contains { normalize($0.typed) == normalize(b.typed) } },
                               typed: input.typed, k: 2)
    let examples = [
        theirs.isEmpty ? "" : "Their own past examples:\n" + theirs.map(pair).joined(separator: "\n"),
        similar.isEmpty ? "" : "Examples of similar typing:\n" + similar.map(pair).joined(separator: "\n"),
    ].filter { !$0.isEmpty }.joined(separator: "\n")
    let phrases = input.phrases.prefix(10).map { head($0, 80) }.joined(separator: "; ")
    let partner = tail(trim(input.partner), 300)  // the latest words matter most
    let typed = head(trim(input.typed), 200)
    let scene = trim(input.scene).isEmpty ? "" : "In view: \(head(trim(input.scene), 400))"
    let now = trim(input.now).isEmpty ? "" : "Now: \(head(trim(input.now), 300))"  // time, and upcoming events on iPhone
    // The partner's latest line is shown on its own; don't repeat it as the last turn.
    var turns = input.turns
    if let last = turns.last, last.speaker == .them, trim(last.text) == trim(input.partner) { turns.removeLast() }
    let budget = max(0, cfg.maxContextChars - len(profile) - len(phrases) - len(partner) - len(typed) - len(scene) - len(now) - len(examples))
    let turnText = trimTurns(turns, maxTurns: cfg.contextTurns, maxChars: budget)
        .map { "\($0.speaker == .me ? "Me" : "Them"): \($0.text)" }
        .joined(separator: "\n")
    return fillTemplate(template, [
        "profile": profile.isEmpty ? "(none)" : profile,
        "phrases": phrases.isEmpty ? "(none)" : phrases,
        "turns": turnText.isEmpty ? "(none)" : turnText,
        "partner": partner.isEmpty ? "(nothing yet)" : partner,
        "typed": typed,
        "scene": scene,
        "now": now,
        "examples": examples,
        "n": String(cfg.candidateCount),
    ].merging(extra) { _, new in new })
}

private let outputPlain = "- Write exactly {{n}} sentences, one per line, as they would say them. No numbering, no quotes, no other text."
private let outputJSON =
    "- Write exactly {{n}} sentences as they would say them, plainest first. Answer only with JSON: {\"sentences\": [the sentences], \"urgent\": true or false}. Urgent is true only for pain, breathing, falls or emergencies."

/// Fixed rules + examples, sent as the session's system instructions; the output rule matches the format asked for.
public func buildInstructions(_ cfg: AppConfig, structured: Bool) -> String {
    let filled = fillTemplate(cfg.instructions, ["output": structured ? outputJSON : outputPlain, "n": String(cfg.candidateCount)])
        .replacing("{{n}}", with: String(cfg.candidateCount))
    return structured ? examplesAsJSON(filled) : filled
}

private func quote(_ s: String) -> String {
    "\"" + s.replacing("\\", with: "\\\\").replacing("\"", with: "\\\"") + "\""
}

/// Examples shown in the shape the answer must take: each example's sentence lines become one JSON line.
public func examplesAsJSON(_ text: String) -> String {
    let lines = text.components(separatedBy: "\n")
    var out: [String] = []
    var i = 0
    while i < lines.count {
        out.append(lines[i])
        if lines[i].hasPrefix("The other person said: "), lines[i].contains(" They typed: ") {
            var sentences: [String] = []
            while i + 1 < lines.count, !trim(lines[i + 1]).isEmpty { i += 1; sentences.append(trim(lines[i])) }
            out.append("{\"sentences\": [" + sentences.map(quote).joined(separator: ", ") + "], \"urgent\": false}")
        }
        i += 1
    }
    return out.joined(separator: "\n")
}

/// Lowercase, keep only letters/numbers/whitespace, collapse whitespace (JS: [^\p{L}\p{N}\s]).
public func normalize(_ s: String) -> String {
    let kept = s.lowercased().unicodeScalars.filter { u in
        if u.properties.isWhitespace { return true }
        switch u.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
             .decimalNumber, .letterNumber, .otherNumber: return true
        default: return false
        }
    }
    return String(String.UnicodeScalarView(kept))
        .split(whereSeparator: { $0.isWhitespace })
        .joined(separator: " ")
}

public func candidateOptions(raw: String, typed: String, n: Int) -> [Option] {
    suggestionOptions(raw.components(separatedBy: .newlines), typed: typed, n: n)
}

/// Cleans model sentences into tiles: no markers/quotes/preambles/duplicates/echo of the typed text; typed text last.
public func suggestionOptions(_ sentences: [String], typed: String, n: Int) -> [Option] {
    let literal = trim(typed)
    var seen: Set<String> = [normalize(literal)]
    var out: [Option] = []
    for line in sentences {
        let cleaned = line.replacing("**", with: "").replacing("__", with: "")  // markdown emphasis
            .replacing(/^\s*(?:[-*•]|\d+[.)])\s+/, with: "")  // list markers need a space: keeps "4.30 is fine."
        let text = trim(trim(cleaned).trimmingCharacters(in: CharacterSet(charactersIn: "\"“”'")))
        let key = normalize(text)
        // Skip empty/punctuation-only lines, preambles ("Here are 3 sentences:") and duplicates.
        if key.isEmpty || text.hasSuffix(":") || seen.contains(key) { continue }
        seen.insert(key)
        out.append(Option(text: text, literal: false))
        if out.count == n { break }
    }
    if !literal.isEmpty { out.append(Option(text: literal, literal: true)) }
    return out
}

public func hitAtK(_ texts: [String], expected: String, k: Int) -> Bool {
    let want = normalize(expected)
    return texts.prefix(k).contains { normalize($0) == want }
}

public func keystrokeSavings(keysTyped: Int, spoken: String) -> (saved: Int, total: Int) {
    let total = len(spoken)
    return (max(0, total - keysTyped), total)
}

public func voicePath(tone: Tone, hasPersonalVoice: Bool, cloudVoiceOn: Bool, online: Bool) -> VoicePath {
    if tone == .neutral { return .local }
    if hasPersonalVoice { return .localTone }
    return cloudVoiceOn && online ? .cloud : .localTone
}

public func toneProsody(_ t: Tone) -> (rate: Double, pitch: Double) {
    switch t {
    case .neutral: (1, 1)
    case .warm: (0.9, 0.95)
    case .urgent: (1.15, 1.1)
    case .joking: (1.05, 1.15)
    }
}

public func topPhrases(saved: [String], counts: [String: Int], limit: Int) -> [String] {
    let learned = counts
        .filter { $0.value >= 2 && !saved.contains($0.key) }
        .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
        .map(\.key)
    return Array((saved + learned).prefix(limit))
}

private func round2(_ x: Double) -> Double { (x * 100).rounded() / 100 }

public func summarizeEval(_ rs: [EvalResult]) -> EvalSummary {
    let n = rs.count
    guard n > 0 else { return EvalSummary(n: 0, hitRate: 0, avgMs: 0, savedPct: 0, onDevicePct: 0) }
    let hits = rs.filter(\.hit)
    let saved = hits.reduce(0) { $0 + keystrokeSavings(keysTyped: $1.typedKeys, spoken: $1.expected).saved }
    let total = hits.reduce(0) { $0 + len($1.expected) }
    return EvalSummary(
        n: n,
        hitRate: round2(Double(hits.count) / Double(n)),
        avgMs: (Double(rs.reduce(0) { $0 + $1.ms }) / Double(n)).rounded(),
        savedPct: total > 0 ? round2(Double(saved) / Double(total)) : 0,
        onDevicePct: round2(Double(rs.filter { $0.source == "on-device" }.count) / Double(n))
    )
}

public enum SyncAction: String, Sendable { case pull, push, none }

/// Sync merge for profile + phrases (last write wins). Never push on a tie: pushing re-stamps the
/// cloud copy as "newest" and could overwrite a newer offline edit made on another device.
public func syncAction(remoteExists: Bool, remoteAt: Double, localAt: Double, dirty: Bool) -> SyncAction {
    if !remoteExists { return .push }
    if remoteAt > localAt { return .pull }
    return dirty ? .push : .none
}

/// Structured suggestions `{sentences, urgent}` from a model response; nil when there's no usable JSON.
public func parseSuggestions(_ raw: String) -> (sentences: [String], urgent: Bool)? {
    guard let start = raw.firstIndex(of: "{"), let end = raw.lastIndex(of: "}"), start < end,
          let obj = try? JSONSerialization.jsonObject(with: Data(raw[start...end].utf8)) as? [String: Any],
          let list = obj["sentences"] as? [Any]
    else { return nil }
    let sentences = list.compactMap { $0 as? String }.map(trim).filter { !$0.isEmpty }.prefix(3)
    guard !sentences.isEmpty else { return nil }
    let urgent = (obj["urgent"] as? NSNumber).map { CFGetTypeID($0) == CFBooleanGetTypeID() && $0.boolValue } ?? false
    return (Array(sentences), urgent)
}

/// Sentences already complete in a streamed, unfinished JSON response (closing quote arrived).
public func partialSentences(_ rawSoFar: String) -> [String] {
    let chars = Array(rawSoFar)
    guard let key = rawSoFar.range(of: "\"sentences\"") else { return [] }
    var i = rawSoFar.distance(from: rawSoFar.startIndex, to: key.upperBound)
    while i < chars.count, chars[i] != "[" { i += 1 }
    guard i < chars.count else { return [] }
    var out: [String] = []
    i += 1
    while i < chars.count {
        let c = chars[i]
        if c == "]" { break }
        if c != "\"" { i += 1; continue }
        var j = i + 1
        while j < chars.count, chars[j] != "\"" { j += chars[j] == "\\" ? 2 : 1 }
        guard j < chars.count else { break }  // string still streaming
        let literal = String(chars[i...j])
        if let s = try? JSONSerialization.jsonObject(with: Data(literal.utf8), options: .fragmentsAllowed) as? String {
            let t = trim(s)
            if !t.isEmpty { out.append(t) }
        }
        i = j + 1
    }
    return out
}

private let cues: Set<String> = ["txt", "text", "tell", "msg"]

/// "tell mna tired" -> "Meena": a cue word first, then a name (full, prefix, or letters-in-order of ≥3).
public func carerCue(_ typed: String, names: [String]) -> String? {
    let words = typed.lowercased().split(whereSeparator: { $0.isWhitespace }).map(String.init)
    guard words.count >= 2, cues.contains(words[0]), words[1].count >= 3 else { return nil }
    let who = words[1]
    func inOrder(_ w: String, _ n: String) -> Bool {
        var it = w.makeIterator(), want = it.next()
        for ch in n where ch == want { want = it.next() }
        return want == nil
    }
    return names.first { name in
        let n = name.lowercased()
        return n == who || n.hasPrefix(who) || (n.first == who.first && inOrder(who, n))
    }
}

// MARK: - Tool fact guard (iPhone on-device tools)

nonisolated(unsafe) private let calendarFact = /(?i)\d|\b(am|pm|o'clock|hours|monday|tuesday|wednesday|thursday|friday|saturday|sunday|january|february|march|april|may|june|july|august|september|october|november|december)\b/
nonisolated(unsafe) private let placeFact = /(?i)\b(i am|i'm|we are|we're) (at|in)\b/

/// The on-device model sometimes skips a tool and invents the answer ("My appointment is at 1700 hours").
/// When the typed words pointed at the calendar or a place but that tool never ran, sentences stating such a
/// fact are dropped: a missing detail is better than a wrong one said in the user's voice.
public func dropUnsupportedFacts(_ sentences: [String], calendarOffered: Bool, calendarRan: Bool,
                                 placeOffered: Bool, placeRan: Bool) -> [String] {
    sentences.filter { s in
        if calendarOffered && !calendarRan && s.contains(calendarFact) { return false }
        if placeOffered && !placeRan && s.contains(placeFact) { return false }
        return true
    }
}

/// Apple's on-device model often leaves a real detail out ("whn s my apt" → "When is my appointment?") even
/// when it's in the prompt. If no sentence mentions `key`, the app's own `fact` goes in second (the first stays
/// the plain reading of what they typed), keeping at most `max` sentences.
public func addFact(_ sentences: [String], fact: String, key: String, max: Int) -> [String] {
    if sentences.contains(where: { $0.localizedCaseInsensitiveContains(key) }) { return sentences }
    var out = sentences
    out.insert(fact, at: min(1, out.count))
    return Array(out.prefix(Swift.max(1, max)))
}

// MARK: - Understand: the other person's line as key words and one plain sentence

public func buildUnderstandPrompt(_ partner: String, _ config: AppConfig) -> String {
    fillTemplate(config.understandTemplate, ["partner": partner.trimmingCharacters(in: .whitespacesAndNewlines)])
}

/// Key words as shown: trimmed, no surrounding punctuation, 1–3 words of at most 24 characters, no repeats, at most 4.
public func cleanKeyWords(_ words: [String]) -> [String] {
    let edge = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".,!?;:\"'“”‘’"))
    var out: [String] = []
    for w in words {
        let t = w.split(whereSeparator: \.isWhitespace).joined(separator: " ").trimmingCharacters(in: edge)
        if t.isEmpty || t.unicodeScalars.count > 24 || t.split(separator: " ").count > 3 { continue }
        if out.contains(where: { $0.lowercased() == t.lowercased() }) { continue }
        out.append(t)
        if out.count == 4 { break }
    }
    return out
}

/// The tile for a key word: same label, its singular ("doctors"), or one of its words ("your doctor").
public func matchTile(_ word: String, tiles: [(id: String, label: String)]) -> String? {
    let w = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    let tokens = w.split(whereSeparator: \.isWhitespace).map(String.init).reversed()  // the last word is usually the noun
    let forms = ([w] + tokens).flatMap { t in t.count > 3 && t.hasSuffix("s") ? [t, String(t.dropLast())] : [t] }
    for f in forms {
        if let hit = tiles.first(where: { $0.label.lowercased() == f }) { return hit.id }
    }
    return nil
}

/// Where a picture drawn for a key word is kept: "w-physio-clinic".
public func wordTileId(_ word: String) -> String {
    let slug = word.lowercased().replacing(/[^a-z0-9]+/, with: "-").trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    return "w-" + slug
}

/// Changes of plan and times read better as words: a drawing of "moved" shows someone moving house.
private let noDraw: Set<String> = ["moved", "cancelled", "canceled", "postponed", "changed", "late", "early", "soon", "later", "now", "today", "tomorrow", "tonight", "yesterday", "morning", "afternoon", "evening", "week", "weekend", "twice", "again"]

/// Worth drawing: a common word. Not times ("3 pm"), and not names, days or places (capitalised): a drawn face for
/// "Meena" would mislead, so those stay word cards.
public func canDraw(_ word: String) -> Bool {
    let w = word.trimmingCharacters(in: .whitespaces)
    return !w.contains(where: \.isNumber) && w.unicodeScalars.count >= 2 && !(w.first?.isUppercase ?? true) && wordTileId(w) != "w-"
        && !noDraw.contains(w.lowercased())
}

/// Eval: every must-have ("physio, Thursday, 3") appears in the key words; "a|b" accepts either. Spaces ignored ("3pm").
public func understandHit(_ words: [String], expected: String) -> Bool {
    let flat = { (t: String) in t.lowercased().filter { !$0.isWhitespace } }
    let got = flat(words.joined(separator: "|"))
    return !words.isEmpty && expected.split(separator: ",").allSatisfy { must in
        must.split(separator: "|").contains { got.contains(flat(String($0))) }
    }
}

private let numberWords = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
/// "3" or "3:30" was said as digits or as a word ("three").
private func saidNumber(_ token: String, _ said: String) -> Bool {
    guard let m = token.firstMatch(of: /\d+/) else { return false }
    let n = String(m.output)
    let word = Int(n).flatMap { numberWords.indices.contains($0) ? numberWords[$0] : nil } ?? "-"
    return said.contains(try! Regex("\\b\(n)\\b")) || said.contains(try! Regex("\\b\(word)\\b"))
        || (n == "20" && said.contains("twenty")) || (n == "30" && said.contains("thirty"))
}

private let filler: Set<String> = ["the", "a", "an", "your", "my", "our", "his", "her", "their", "you", "i", "me", "we", "he", "she", "they", "it",
    "is", "are", "was", "were", "am", "be", "been", "will", "would", "can", "could", "should", "shall", "do", "does", "did", "have", "has", "had", "to", "of", "and", "or", "but", "with", "for", "on", "in", "at", "what", "how", "why", "who", "this", "that", "there", "here", "so", "then", "just", "very"]

/// Only key words that were actually said: a made-up name ("Emma") would mislead the person most relying on it.
/// Times may be rewritten ("three" → "3 pm"); filler alone ("you") is dropped. The start of the sentence is
/// capitalised anyway, so a word found there is lower-cased.
public func groundedKeyWords(_ words: [String], said: String) -> [String] {
    let s = said.lowercased()
    return words.filter { w in
        // "3:30": only the hour has to have been said ("half past three").
        let real = w.lowercased().replacing(/(\d+):\d+/, with: { $0.output.1 }).split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init).filter { !filler.contains($0) }
        return !real.isEmpty && real.allSatisfy { t in t.contains(where: \.isNumber) ? saidNumber(t, s) : t == "am" || t == "pm" || s.contains(t) }
    }.map { w in
        // Casing as it was said ("MEENA", "Physio" → "Meena", "physio"): names stay capitalised, other words don't,
        // which decides whether a picture may be drawn. Not found, or at the sentence start: ALL CAPS → lower case.
        if let r = said.range(of: w, options: .caseInsensitive), r.lowerBound > said.startIndex { return String(said[r]) }
        return w.filter(\.isLetter).count >= 2 && w == w.uppercased() ? w.lowercased() : w
    }
}
