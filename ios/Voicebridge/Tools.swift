import CoreLocation
import EventKit
import Foundation
import FoundationModels
import VoicebridgeCore

/// Someone the user can text from Voicebridge (picked from Contacts; kept on this iPhone, never synced).
struct Carer: Codable, Hashable, Sendable {
    var name: String
    var phone: String
}

/// A text to a carer (\"tell mna tired\"). Never sent by the app: the user taps it, then Send in Messages.
struct Draft: Identifiable, Equatable, Sendable {
    let id = UUID()
    var carer: Carer
    var text: String
}

// MARK: - Tools (run on this iPhone; with cloud fallback on, Gemini may call them too)

/// Which tools actually ran during one request (the fact guard needs to know).
final class ToolLog: @unchecked Sendable {
    private let lock = NSLock()
    private var names: Set<String> = []
    func ran(_ name: String) { lock.withLock { _ = names.insert(name) } }
    func didRun(_ name: String) -> Bool { lock.withLock { names.contains(name) } }
}

/// The current time (and, when asked about, upcoming events) goes straight into the prompt: as tools, the small
/// model often skipped the call and guessed ("The time is noon.", "My appointment is at 1700 hours.").
enum Clock {
    static func now(_ date: Date = .now) -> String {
        date.formatted(.dateTime.weekday(.wide).day().month(.wide).year().hour().minute())
    }
}

struct WhereAmITool: Tool {
    let name = "whereAmI"
    let description = "Where the person is right now (building, street, area, city). Call it whenever they ask or say where they are."
    @Generable struct Arguments {}
    var place: @Sendable () async -> String? = { await Locator.shared.place() }
    var log: ToolLog?

    func call(arguments: Arguments) async throws -> String {
        guard let here = await place() else { return "Location not available." }
        log?.ran(name)  // only a real place counts: otherwise the guard drops any "I'm at …"
        return here
    }
}

/// Which tools a request gets: only those the typed words point to. A small on-device model given every
/// tool calls them all and puts the results everywhere (eval/README.md); fewer tools also save its tokens.
enum ToolChoice {
    private static let timeWords: Set<String> = ["tm", "time", "tdy", "today", "date", "day", "clock"]
    private static let calendarWords: Set<String> = ["apt", "appt", "apmt", "appointment", "dr", "doc", "doctor", "mtg",
                                                     "meeting", "tmrw", "tomorrow", "nxt", "next", "whn", "when", "wk", "week"]
    private static let placeWords: Set<String> = ["whr", "where", "wr", "here", "loc", "location", "address"]

    static func wants(_ typed: String) -> (time: Bool, calendar: Bool, place: Bool) {
        let words = Set(typed.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init))
        return (!words.isDisjoint(with: timeWords), !words.isDisjoint(with: calendarWords), !words.isDisjoint(with: placeWords))
    }

    /// "tell mna tired" → (Meena, "tired"): the cue and name are handled by the app, only the message is expanded.
    static func message(_ typed: String, carers: [Carer]) -> (carer: Carer, body: String)? {
        guard let name = carerCue(typed, names: carers.map(\.name)), let carer = carers.first(where: { $0.name == name })
        else { return nil }
        let body = typed.split(whereSeparator: { $0.isWhitespace }).dropFirst(2).joined(separator: " ")
        return body.isEmpty ? nil : (carer, body)
    }
}

// MARK: - Sources

enum CalendarReader {
    static var authorized: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    static func requestAccess() async -> Bool {
        (try? await EKEventStore().requestFullAccessToEvents()) ?? false
    }

    static func upcoming(days: Int) async -> [String] {
        guard authorized else { return [] }
        let store = EKEventStore()
        let end = Calendar.current.date(byAdding: .day, value: max(1, min(days, 7)), to: .now)!
        let events = store.events(matching: store.predicateForEvents(withStart: .now, end: end, calendars: nil))
        return events.prefix(5).map { e in
            let when = e.startDate.formatted(.dateTime.weekday(.wide).day().month(.wide).hour().minute())
            return [e.title ?? "Event", when, e.location].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: ", ")
        }
    }
}

/// One-shot location → place name. The place name comes from Apple's geocoding service.
@MainActor
final class Locator: NSObject, CLLocationManagerDelegate {
    static let shared = Locator()
    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<CLLocation?, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    var authorized: Bool { [.authorizedWhenInUse, .authorizedAlways].contains(manager.authorizationStatus) }
    func requestPermission() { manager.requestWhenInUseAuthorization() }

    func place() async -> String? {
        guard authorized else { return nil }
        let location: CLLocation? = await withCheckedContinuation { c in
            waiting?.resume(returning: nil)
            waiting = c
            manager.requestLocation()
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(5))
                self?.finish(nil)  // no fix in time: answer without a place
            }
        }
        guard let location, let p = try? await CLGeocoder().reverseGeocodeLocation(location).first else { return nil }
        var parts: [String] = []
        for part in [p.name, p.thoroughfare, p.subLocality, p.locality] {
            if let part, !part.isEmpty, !parts.contains(part) { parts.append(part) }
        }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    private func finish(_ location: CLLocation?) {
        waiting?.resume(returning: location)
        waiting = nil
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let last = locations.last
        Task { @MainActor in self.finish(last) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.finish(nil) }
    }
}
