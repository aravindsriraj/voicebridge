import Foundation
import VoicebridgeCore

/// Profile, saved phrases and spoken-sentence counts. Stored on this device only (Application Support).
/// Conversation turns are never stored; they live in memory in AppModel.
struct LocalData: Codable {
    var profile = Profile.empty
    /// Starter phrases for a new user (editable in Settings).
    var phrases = ["Yes.", "No.", "Thank you.", "Please wait, I'm typing.", "Can you repeat that?", "I need help."]
    var spokenCounts: [String: Int] = [:]
    /// Seconds since 1970 of the last real edit to profile/phrases (last-write-wins sync).
    var updatedAt: Double?
    /// An edit not yet uploaded (sync pushes only real, unsynced edits).
    var dirty: Bool?
    /// People to text (name + number). On this iPhone only: never synced.
    var carers: [Carer]?
    /// Personal picture tiles (pictures in TileFiles). On this iPhone only: never synced.
    var myTiles: [Tile]?
    /// "Sounds like me": what they typed and the sentence they chose. On this iPhone only: never synced.
    var learned: [Learned]?
}

@MainActor
final class LocalStore: ObservableObject {
    @Published var data: LocalData

    private static let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("voicebridge.json")

    private var lastSaved = ""

    init() {
        data = (try? JSONDecoder().decode(LocalData.self, from: Data(contentsOf: Self.url))) ?? LocalData()
        lastSaved = snapshot
    }

    /// Profile + phrases, the part that syncs; only real changes to it move updatedAt.
    private var snapshot: String {
        String(decoding: (try? JSONEncoder().encode([data.profile.name, data.profile.people, data.profile.places,
                                                     data.profile.style] + data.phrases)) ?? Data(), as: UTF8.self)
    }

    /// Returns true when profile/phrases were edited (so sync should push).
    @discardableResult
    func save(markEdited: Bool = true) -> Bool {
        let edited = snapshot != lastSaved
        if edited && markEdited {
            data.updatedAt = Date().timeIntervalSince1970
            data.dirty = true
        }
        lastSaved = snapshot
        try? FileManager.default.createDirectory(at: Self.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(data).write(to: Self.url, options: .atomic)
        return edited
    }
}
