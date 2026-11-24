import Foundation
import VoicebridgeCore

/// A picture tile. Built-ins use the asset `tile-<id>`; personal tiles (`builtIn == false`) keep their
/// picture in Application Support (see TileFiles).
struct Tile: Codable, Identifiable, Hashable {
    var id: String
    var label: String
    var group: String
    var builtIn: Bool = true
}

/// The built-in set and the shared drawing style, from shared/tiles.json (also used by the web app).
/// Built-in examples of common typing (shared/examples.json); the closest two go with each request.
enum ExampleBank {
    static let all: [Learned] = {
        let url = Bundle.main.url(forResource: "examples", withExtension: "json")!
        return try! JSONDecoder().decode([Learned].self, from: Data(contentsOf: url))
    }()
}

enum TileCatalog {
    private struct File: Decodable {
        struct Entry: Decodable { let id, label, group: String }
        let style: String; let groups: [String]; let tiles: [Entry]
    }
    private static let file: File = {
        let url = Bundle.main.url(forResource: "tiles", withExtension: "json")!
        return try! JSONDecoder().decode(File.self, from: Data(contentsOf: url))
    }()
    static let style = file.style
    static let groups = file.groups
    static let builtIns = file.tiles.map { Tile(id: $0.id, label: $0.label, group: $0.group) }
    static let myGroup = "My tiles"
}
