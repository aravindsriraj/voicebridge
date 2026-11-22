import FirebaseRemoteConfig
import Foundation
import VoicebridgeCore

/// Remote Config over the bundled shared/defaults.json; offline or failing fetch keeps defaults.
@MainActor
final class ConfigStore: ObservableObject {
    @Published var config: AppConfig

    private static let defaultsJSON: [String: Any] = {
        let url = Bundle.main.url(forResource: "defaults", withExtension: "json")!
        return try! JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
    }()

    static func decode(_ dict: [String: Any]) -> AppConfig {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return try! d.decode(AppConfig.self, from: JSONSerialization.data(withJSONObject: dict))
    }

    init() { config = Self.decode(Self.defaultsJSON) }

    static let v2DevBundledOnly = true

    func refresh() async {
        // v2 in development: the deployed Remote Config still holds v1's prompt.
        // Bundled defaults until v2 ships with its template (plan Task 9 removes this).
        if Self.v2DevBundledOnly { return }
        let rc = RemoteConfig.remoteConfig()
        rc.setDefaults(Self.defaultsJSON.mapValues { $0 as! NSObject })
        _ = try? await rc.fetchAndActivate()
        var merged: [String: Any] = [:]
        for (key, value) in Self.defaultsJSON {
            if let n = value as? NSNumber, CFGetTypeID(n) == CFBooleanGetTypeID() {
                merged[key] = rc[key].boolValue
            } else {
                merged[key] = value is NSNumber ? rc[key].numberValue.intValue : rc[key].stringValue
            }
        }
        config = Self.decode(merged)
    }
}
