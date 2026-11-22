import Foundation
import FoundationModels
import UIKit
import VoicebridgeCore

/// The core loop: typed text → debounced suggestions → the user taps one → it is spoken.
/// Nothing is ever spoken without a tap.
@MainActor
final class AppModel: ObservableObject {
    @Published var typed = "" { didSet { typedChanged(from: oldValue) } }
    @Published var partner = ""
    @Published private(set) var turns: [Turn] = []
    @Published private(set) var options: [Option] = []
    @Published private(set) var source: Source?
    @Published private(set) var status = ""
    @Published private(set) var keysTyped = 0
    @Published private(set) var savedTotal = (saved: 0, total: 0)
    @Published var tone: Tone = .neutral
    @Published private(set) var speaking = false
    /// A suggestion request is in flight (previous options stay visible, dimmed).
    @Published private(set) var thinking = false
    /// Options answer what the other person said (nothing typed yet).
    @Published private(set) var replying = false
    /// The partner line already answered: no replies are offered for it again.
    private var repliedTo = ""
    private var replyCache: (to: String, options: [Option])?
    /// Look: a photo read into text; shapes suggestions until removed or 10 minutes pass.
    @Published private(set) var scene: LookScene?
    @Published private(set) var reading = false
    /// A text to a carer ("tell mna tired"), shown as its own tile; sent only from Messages.
    @Published var draft: Draft?

    let store = LocalStore()
    let configStore = ConfigStore()
    let speaker = Speaker()
    let listener = Listener()
    let sync = Sync()

    private var task: Task<Void, Never>?
    private var requestID = 0
    private var resetting = false

    var quickPhrases: [String] {
        topPhrases(saved: store.data.phrases, counts: store.data.spokenCounts, limit: 10)
    }

    private var cloudSuggestions: Bool { UserDefaults.standard.bool(forKey: "cloudSuggestions") }

    private func typedChanged(from old: String) {
        guard !resetting else { return }
        keysTyped += abs(typed.unicodeScalars.count - old.unicodeScalars.count)
        refresh()
    }

    /// Suggestions for what's typed; with nothing typed, replies to what the other person just said.
    private func refresh() {
        task?.cancel()
        requestID += 1
        let id = requestID
        draft = nil  // a draft belongs to the text that produced it
        let isEmpty = typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let replyTo = isEmpty && !partner.isEmpty && partner != repliedTo ? partner : ""
        replying = !replyTo.isEmpty
        guard !isEmpty || replying else {
            options = []; source = nil; status = ""; thinking = false
            return
        }
        if replying, let cached = replyCache, cached.to == replyTo {
            options = cached.options; status = ""; thinking = false  // typed, then cleared
            return
        }
        let config = configStore.config
        // "tell mna tired": only the message ("tired") is expanded; the tile texts it to Meena.
        let message = ToolChoice.message(typed, carers: store.data.carers ?? [])
        let want = ToolChoice.wants(typed)
        let calendarOn = want.calendar && UserDefaults.standard.bool(forKey: "toolCalendar") && CalendarReader.authorized
        let input = PromptInput(typed: message?.body ?? typed, partner: partner, turns: turns,
                                profile: store.data.profile, phrases: quickPhrases, scene: currentScene?.text ?? "",
                                now: want.time || calendarOn ? Clock.now() : "")  // no events to read: no time for "apt"
        let cloud = cloudSuggestions
        let log = ToolLog()
        let tools = toolsFor(typed: typed, log: log)
        let fullTyped = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        // A time or place may be stated only if its tool actually ran (the model sometimes guesses).
        let checked = { (options: [Option]) -> [Option] in
            let kept = dropUnsupportedFacts(options.filter { !$0.literal }.map(\.text),
                                            calendarOffered: false, calendarRan: false,
                                            placeOffered: tools.contains { $0 is WhereAmITool }, placeRan: log.didRun("whereAmI"))
            return options.filter { $0.literal || kept.contains($0.text) }
        }
        task = Task { [weak self] in
            // The partner's line arrives whole: replies don't wait for typing to pause.
            if replyTo.isEmpty { try? await Task.sleep(for: .milliseconds(config.debounceMs)) }
            guard !Task.isCancelled else { return }
            var input = input
            if calendarOn {  // looked up by the app, not left to the model's choice to call a tool
                let events = await CalendarReader.upcoming(days: 7)
                input.now += events.isEmpty ? ". No upcoming events." : ". Upcoming: " + events.joined(separator: "; ")
                guard !Task.isCancelled else { return }  // spoken or cleared meanwhile: no request, no spinner
            }
            self?.thinking = true
            let r = await Suggester(config: config, cloudAllowed: cloud).suggest(input, reply: !replyTo.isEmpty, tools: tools) { [weak self] partial in
                // Shown dimmed until the full answer arrives; only for the newest request.
                guard let self, id == self.requestID, self.thinking else { return }
                self.options = checked(partial)
            }
            // Only the newest request may update the screen.
            guard let self, !Task.isCancelled, id == self.requestID else { return }
            self.thinking = false
            // "tell mna im tird": tiles expand the message, but "Say as typed" stays the full text.
            self.options = checked(r.options).map { o in
                o.literal && message != nil ? Option(text: fullTyped, literal: true) : o
            }
            if let message, let first = self.options.first(where: { !$0.literal }) {
                self.draft = Draft(carer: message.carer, text: first.text)
            }
            if !replyTo.isEmpty && r.source != .error { self.replyCache = (replyTo, r.options) }
            if r.urgent && self.tone == .neutral { self.tone = .urgent }  // the user can still change it
            self.source = r.source
            self.status = r.source == .error ? Self.errorStatus(cloud: cloud) : ""
        }
    }

    private static func errorStatus(cloud: Bool) -> String {
        let device = Suggester.onDeviceStatus
        if !device.available && !cloud {
            return "On-device AI isn't available (\(device.reason)). You can still speak what you typed, or turn on cloud suggestions in Settings."
        }
        return "Couldn't get suggestions right now. You can still speak what you typed."
    }

    /// Speak the chosen option. Called only from a user tap.
    func speak(_ option: Option) async {
        let text = option.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let s = keystrokeSavings(keysTyped: keysTyped, spoken: text)
        savedTotal = (savedTotal.saved + s.saved, savedTotal.total + s.total)
        turns.append(Turn(.me, text))
        store.data.spokenCounts[text, default: 0] += 1
        repliedTo = partner  // answered: don't offer replies to that line again
        store.save()
        clearTyped()
        let toneNow = tone
        tone = .neutral  // a tone applies to the next sentence only
        speaking = true
        listener.pause()  // never transcribe our own voice as the other person
        let finished = await speaker.speak(text, tone: toneNow, config: configStore.config,
                                           cloudVoiceOn: UserDefaults.standard.bool(forKey: "cloudVoice"))
        guard finished else { return }  // a newer sentence owns the voice, listener and panel
        listener.resume()
        speaking = false
    }

    /// Clear the text field in one tap without counting it as keystrokes.
    func clearTyped() {
        resetting = true
        typed = ""
        resetting = false
        task?.cancel()
        keysTyped = 0
        options = []; source = nil; status = ""; thinking = false
    }

    /// On-device tools for this request: only those the typed words point to, and Calendar / Location only
    /// when switched on in Settings and allowed.
    private func toolsFor(typed: String, log: ToolLog) -> [any FoundationModels.Tool] {
        let want = ToolChoice.wants(typed)
        let defaults = UserDefaults.standard
        var tools: [any FoundationModels.Tool] = []
        if want.place, defaults.bool(forKey: "toolLocation"), Locator.shared.authorized { tools.append(WhereAmITool(log: log)) }
        return tools
    }

    var currentScene: LookScene? {
        guard let scene, Date.now.timeIntervalSince(scene.at) < Look.ttl else { return nil }
        return scene
    }

    /// Reads a photo once (on this iPhone; the cloud only if allowed and needed), then refreshes suggestions.
    func look(at image: UIImage) async {
        reading = true
        status = ""
        let s = await Look.read(image, cloudAllowed: cloudSuggestions, config: configStore.config)
        reading = false
        scene = s
        if s == nil { status = "Couldn't read anything in that photo." }
        replyCache = nil  // the photo changes what fits
        refresh()
    }

    func removeScene() {
        scene = nil
        replyCache = nil
        refresh()
    }

    /// The clear button: empties the field and brings back replies to the other person, if any.
    func clearTypedByUser() {
        clearTyped()
        refresh()
    }

    /// Mic on/off. Off by default; the other person's speech is turned into text on this iPhone.
    func toggleListening() async {
        if listener.isOn { listener.stop() } else { await listener.start { [weak self] in self?.heard($0) } }
    }

    func heard(_ utterance: String) {
        partner = utterance
        turns.append(Turn(.them, utterance))
        if typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { refresh() }  // instant replies
    }

    func clearConversation() {
        turns = []
        partner = ""
        scene = nil
        replyCache = nil
    }
}
