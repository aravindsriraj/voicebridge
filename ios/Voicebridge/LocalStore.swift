import Foundation
import VoicebridgeCore

/// Profile, saved phrases and spoken-sentence counts. Stored on this device only (Application Support).
/// Conversation turns are never stored; they live in memory in AppModel.
struct LocalData: Codable {
    var profile = Profile.empty
    /// Starter phrases for a new user (editable in Settings).
    var phrases = ["Yes.", "No.", "Thank you.", "Please wait, I'm typing.", "Can you repeat that?", "I need help."]
    var spokenCounts: [String: Int] = [:]
}

@MainActor
final class LocalStore: ObservableObject {
    @Published var data: LocalData

    private static let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("voicebridge.json")

    init() {
        data = (try? JSONDecoder().decode(LocalData.self, from: Data(contentsOf: Self.url))) ?? LocalData()
    }

    func save() {
        try? FileManager.default.createDirectory(at: Self.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(data).write(to: Self.url, options: .atomic)
    }
}
