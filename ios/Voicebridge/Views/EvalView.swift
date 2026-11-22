import SwiftUI
import UIKit
import VoicebridgeCore

private struct EvalItem: Codable { let partner, typed, expected, style, area: String; let set: String? }
private struct EvalSet: Codable { let profile: Profile; let items: [EvalItem] }
private struct EvalRow: Codable, Identifiable {
    let id: Int
    let item: EvalItem
    let options: [String]
    let hit: Bool
    let ms: Int
    let source: String
    let error: String?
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
                        Text("\(r.id). \(r.item.typed) → \(r.item.expected)").font(.headline)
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
        let suggester = Suggester(config: config, cloudAllowed: cloud)
        for (i, item) in evalSet.items.enumerated() {
            let r = await suggester.suggest(PromptInput(typed: item.typed, partner: item.partner, profile: evalSet.profile),
                                            reply: item.style == "reply")
            let options = r.options.filter { !$0.literal }.map(\.text)
            rows.append(EvalRow(id: i + 1, item: item, options: options, hit: hitAtK(options, expected: item.expected, k: 3),
                                ms: r.ms, source: r.source.rawValue, error: r.error))
        }
        running = false
    }

    private func summary(_ style: String) -> EvalSummary {
        // Held-out items are never used to tune the prompt; scored separately.
        summarizeEval(rows.filter { style == "holdout" ? $0.item.set == "holdout" : $0.item.set == nil && $0.item.style == style }.map {
            EvalResult(hit: $0.hit, ms: $0.ms, source: $0.source, typedKeys: $0.item.typed.unicodeScalars.count, expected: $0.item.expected)
        })
    }

    private struct Summary: Codable { let cloudAllowed, structured: Bool; let short, initials, holdout, reply: EvalSummary }
    private struct Full: Codable { let summary: Summary; let rows: [EvalRow] }

    private var summaryValue: Summary { Summary(cloudAllowed: cloud, structured: !ProcessInfo.processInfo.arguments.contains("--plain") && config.structuredOutput, short: summary("short"), initials: summary("initials"), holdout: summary("holdout"), reply: summary("reply")) }
    private func json<T: Encodable>(_ v: T) -> String {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return String(decoding: try! e.encode(v), as: UTF8.self)
    }
    private var summaryJSON: String { json(summaryValue) }
    private var fullJSON: String { json(Full(summary: summaryValue, rows: rows)) }
}
