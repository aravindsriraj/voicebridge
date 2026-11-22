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
}

public struct PromptInput: Sendable {
    public var typed, partner: String
    public var turns: [Turn]
    public var profile: Profile
    public var phrases: [String]
    public init(typed: String, partner: String = "", turns: [Turn] = [], profile: Profile = .empty, phrases: [String] = []) {
        self.typed = typed; self.partner = partner; self.turns = turns; self.profile = profile; self.phrases = phrases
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

public func buildPrompt(_ input: PromptInput, _ cfg: AppConfig) -> String {
    // Every field is capped; conversation turns get whatever budget is left, so the prompt stays bounded.
    let p = input.profile
    let profile = [("Name", p.name), ("People", p.people), ("Places", p.places), ("Style", p.style)]
        .filter { !trim($0.1).isEmpty }
        .map { "\($0.0): \(head(trim($0.1), 150))" }
        .joined(separator: "\n")
    let phrases = input.phrases.prefix(10).map { head($0, 80) }.joined(separator: "; ")
    let partner = tail(trim(input.partner), 300)  // the latest words matter most
    let typed = head(trim(input.typed), 200)
    // The partner's latest line is shown on its own; don't repeat it as the last turn.
    var turns = input.turns
    if let last = turns.last, last.speaker == .them, trim(last.text) == trim(input.partner) { turns.removeLast() }
    let budget = max(0, cfg.maxContextChars - len(profile) - len(phrases) - len(partner) - len(typed))
    let turnText = trimTurns(turns, maxTurns: cfg.contextTurns, maxChars: budget)
        .map { "\($0.speaker == .me ? "Me" : "Them"): \($0.text)" }
        .joined(separator: "\n")
    return fillTemplate(cfg.promptTemplate, [
        "profile": profile.isEmpty ? "(none)" : profile,
        "phrases": phrases.isEmpty ? "(none)" : phrases,
        "turns": turnText.isEmpty ? "(none)" : turnText,
        "partner": partner.isEmpty ? "(nothing yet)" : partner,
        "typed": typed,
        "n": String(cfg.candidateCount),
    ])
}

/// Fixed rules + examples, sent as the session's system instructions.
public func buildInstructions(_ cfg: AppConfig) -> String {
    fillTemplate(cfg.instructions, ["n": String(cfg.candidateCount)])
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
    let literal = trim(typed)
    var seen: Set<String> = [normalize(literal)]
    var out: [Option] = []
    for line in raw.components(separatedBy: .newlines) {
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
