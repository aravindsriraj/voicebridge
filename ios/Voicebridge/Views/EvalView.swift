import FoundationModels
import SwiftUI
import UIKit
import VoicebridgeCore

private struct Check: Codable { let kind: String; let texts: [String] }
private struct EvalItem: Codable { let partner, typed, expected, style, area: String; let set: String?; let check: Check?; let learned: [Learned]? }
private struct EvalSet: Codable { let profile: Profile; let items: [EvalItem] }
private struct EvalRow: Codable, Identifiable {
    let id: Int
    let item: EvalItem
    let options: [String]
    let hit: Bool
    let ms: Int
    let source: String
    let error: String?
    var draft: String?
    /// Personal items run twice: "without" and "with" their learned pairs.
    var variant: String?
}

/// Fixed stand-ins so tool runs are repeatable: an appointment, a place, a time, two carers.
private enum Stub {
    static let carers = [Carer(name: "Meena", phone: "+910000000001"), Carer(name: "Anu", phone: "+910000000002")]
    static let event = "Appointment with Dr. Rao, Thursday 26 November, 3:00 pm, City Hospital"
    static let now = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 24, hour: 16, minute: 10))!
    /// Same choice as the app (ToolChoice), with stand-in sources.
    static let place = "City Hospital, Main Road, Chennai"
    /// Same choice as the app: Best quality gets the place as a tool, on this iPhone it goes in the prompt.
    static func tools(typed: String, cloudFirst: Bool, log: ToolLog) -> [any FoundationModels.Tool] {
        ToolChoice.wants(typed).place && cloudFirst ? [WhereAmITool(place: { place }, log: log)] : []
    }

    /// Pass/fail for a tool item; `wrongDraft` when a text was prepared that shouldn't have been.
    static func score(_ c: Check, options: [String], draft: Draft?) -> (pass: Bool, wrongDraft: Bool) {
        let has = { (s: String) in c.texts.contains { s.localizedCaseInsensitiveContains($0) } }
        switch c.kind {
        case "later": return (!options.isEmpty && !has(options[0]) && options.dropFirst().contains(where: has), draft != nil)
        case "draft": return (draft.map { has($0.carer.name) } ?? false, draft.map { !has($0.carer.name) } ?? false)
        case "noDraft": return (draft == nil, draft != nil)
        case "firstQuestion": return (options.first.map { $0.hasSuffix("?") && has($0) } ?? false, draft != nil)
        default: return (false, false)
        }
    }
}

private let evalSet: EvalSet = {
    let url = Bundle.main.url(forResource: "eval", withExtension: "json")!
    return try! JSONDecoder().decode(EvalSet.self, from: Data(contentsOf: url))
}()

/// Hidden evaluation screen: runs shared/eval.json through the real model and scores it.
struct EvalView: View {
    let config: AppConfig
    @State private var cloud = false
    @State private var running = false
    @State private var rows: [EvalRow] = []

    var body: some View {
        List {
            Section {
                Text(Suggester.onDeviceStatus.reason)
                Toggle("Allow cloud fallback", isOn: $cloud).disabled(running)
                Button(running ? "Running \(rows.count)/\(evalSet.items.count)…" : "Run eval (\(evalSet.items.count) items)") {
                    Task { await run() }
                }
                .disabled(running)
                if !rows.isEmpty && !running {
                    Text(summaryJSON).font(.caption.monospaced())
                    Button("Copy JSON") { UIPasteboard.general.string = fullJSON }
                }
            }
            Section("Results") {
                ForEach(rows) { r in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(r.id). \(r.item.typed) → \(r.item.expected)\(r.variant.map { " (\($0))" } ?? "")").font(.headline)
                        Text(r.options.isEmpty ? (r.error ?? "") : r.options.joined(separator: " | ")).font(.callout)
                        Text("\(r.hit ? "✓ " : "")\(r.ms) ms · \(r.source)").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Evaluation")
        .task {
            // Dev: `--auto-eval` (optionally `--cloud`) runs the eval on launch and prints JSON to the console.
            let args = ProcessInfo.processInfo.arguments
            guard args.contains("--auto-eval"), rows.isEmpty else { return }
            cloud = args.contains("--cloud")
            await run()
            print("EVAL_JSON_BEGIN\n\(fullJSON)\nEVAL_JSON_END")
        }
    }

    private func run() async {
        running = true
        rows = []
        var config = config
        if ProcessInfo.processInfo.arguments.contains("--plain") { config.structuredOutput = false }  // dev: compare paths
        // `--best`: Best quality (cloud first, on-device backup).
        let best = ProcessInfo.processInfo.arguments.contains("--best")
        let suggester = Suggester(config: config, cloudAllowed: cloud || best, cloudFirst: best)
        // `--tools`: only the on-device tool items (with stand-in data); otherwise everything else.
        let toolsRun = ProcessInfo.processInfo.arguments.contains("--tools")
        // `--personal`: only the "sounds like me" items, each without and with its learned pairs.
        let personalRun = ProcessInfo.processInfo.arguments.contains("--personal")
        // `--understand`: only the Help me understand items (key words and a plain sentence).
        let understandRun = ProcessInfo.processInfo.arguments.contains("--understand")
        let runs = evalSet.items.enumerated().flatMap { i, item -> [(Int, EvalItem, String?)] in
            guard (item.style == "tool") == toolsRun, (item.style == "personal") == personalRun,
                  (item.style == "understand") == understandRun else { return [] }
            return personalRun ? [(i, item, "without"), (i, item, "with")] : [(i, item, nil)]
        }
        for (i, item, variant) in runs {
            if item.style == "understand" {
                let start = Date()
                let u = await suggester.understand(item.partner)
                rows.append(EvalRow(id: i + 1, item: item, options: u.map { [$0.words.joined(separator: ", "), $0.simple] } ?? [],
                                    hit: u.map { understandHit($0.words, expected: item.expected) } ?? false,
                                    ms: Int(Date().timeIntervalSince(start) * 1000), source: u?.source.rawValue ?? "error",
                                    error: nil, draft: nil, variant: nil))
                continue
            }
            let log = ToolLog()
            let tools = item.check == nil ? [] : Stub.tools(typed: item.typed, cloudFirst: best, log: log)
            let message = item.check == nil ? nil : ToolChoice.message(item.typed, carers: Stub.carers)
            let want = ToolChoice.wants(item.typed)
            let herePrompt = item.check != nil && want.place && !best
            if herePrompt { log.ran("whereAmI") }
            let now = item.check == nil || !(want.time || want.calendar || want.place) ? ""
                : Clock.now(Stub.now) + (herePrompt ? ". Here: " + Stub.place : "")
                    + (want.calendar ? ". Upcoming: " + Stub.event : "")
            let r = await suggester.suggest(PromptInput(typed: message?.body ?? item.typed, partner: item.partner,
                                                        profile: evalSet.profile, now: now,
                                                        learned: variant == "with" ? item.learned ?? [] : [],
                                                        bank: ProcessInfo.processInfo.arguments.contains("--no-bank") ? [] : ExampleBank.all),
                                            reply: item.style == "reply", tools: tools)
            // Same fact guard as the app.
            var options = item.check == nil ? r.options.filter { !$0.literal }.map(\.text)
                : dropUnsupportedFacts(r.options.filter { !$0.literal }.map(\.text),
                                       calendarOffered: false, calendarRan: false,
                                       placeOffered: want.place, placeRan: log.didRun("whereAmI"))
            // Same added facts as the app, when the model left them out.
            if item.check != nil && want.place { options = addFact(options, fact: "I'm at \(Stub.place).", key: "City Hospital", max: config.candidateCount) }
            if item.check != nil && want.calendar { options = addFact(options, fact: Stub.event + ".", key: "Thursday", max: config.candidateCount) }
            let draft = message.flatMap { m in options.first.map { Draft(carer: m.carer, text: $0) } }
            let hit = item.check.map { Stub.score($0, options: options, draft: draft).pass }
                ?? hitAtK(options, expected: item.expected, k: 3)
            rows.append(EvalRow(id: i + 1, item: item, options: options, hit: hit, ms: r.ms, source: r.source.rawValue,
                                error: r.error, draft: draft.map { "\($0.carer.name): \($0.text)" }, variant: variant))
        }
        running = false
    }

    private func summary(_ style: String, variant: String? = nil) -> EvalSummary {
        // Held-out items are never used to tune the prompt; scored separately.
        summarizeEval(rows.filter { $0.variant == variant }.filter { style == "holdout" ? $0.item.set == "holdout" : $0.item.set == nil && $0.item.style == style }.map {
            EvalResult(hit: $0.hit, ms: $0.ms, source: $0.source, typedKeys: $0.item.typed.unicodeScalars.count, expected: $0.item.expected)
        })
    }

    private struct Summary: Codable { let cloudAllowed, structured: Bool; let short, initials, holdout, reply, tool, personalWithout, personalWith, understand: EvalSummary; let wrongDrafts: Int }
    private struct Full: Codable { let summary: Summary; let rows: [EvalRow] }

    private var summaryValue: Summary { Summary(cloudAllowed: cloud, structured: !ProcessInfo.processInfo.arguments.contains("--plain") && config.structuredOutput, short: summary("short"), initials: summary("initials"), holdout: summary("holdout"), reply: summary("reply"), tool: summary("tool"), personalWithout: summary("personal", variant: "without"), personalWith: summary("personal", variant: "with"), understand: summary("understand"), wrongDrafts: wrongDrafts) }
    private var wrongDrafts: Int {
        rows.filter { r in r.item.check.map { c in Stub.score(c, options: r.options, draft: r.draft.map { d in Draft(carer: Carer(name: String(d.prefix { $0 != ":" }), phone: ""), text: "") }).wrongDraft } ?? false }.count
    }
    private func json<T: Encodable>(_ v: T) -> String {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return String(decoding: try! e.encode(v), as: UTF8.self)
    }
    private var summaryJSON: String { json(summaryValue) }
    private var fullJSON: String { json(Full(summary: summaryValue, rows: rows)) }
}
