import Foundation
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
        task?.cancel()
        requestID += 1
        let id = requestID
        guard !typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            options = []; source = nil; status = ""; thinking = false
            return
        }
        let config = configStore.config
        let input = PromptInput(typed: typed, partner: partner, turns: turns,
                                profile: store.data.profile, phrases: quickPhrases)
        let cloud = cloudSuggestions
        task = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(config.debounceMs))
            guard !Task.isCancelled else { return }
            self?.thinking = true
            let r = await Suggester(config: config, cloudAllowed: cloud).suggest(input) { [weak self] partial in
                // Shown dimmed until the full answer arrives; only for the newest request.
                guard let self, id == self.requestID, self.thinking else { return }
                self.options = partial
            }
            // Only the newest request may update the screen.
            guard let self, !Task.isCancelled, id == self.requestID else { return }
            self.thinking = false
            self.options = r.options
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

    /// Mic on/off. Off by default; the other person's speech is turned into text on this iPhone.
    func toggleListening() async {
        if listener.isOn { listener.stop() } else { await listener.start { [weak self] in self?.heard($0) } }
    }

    func heard(_ utterance: String) {
        partner = utterance
        turns.append(Turn(.them, utterance))
    }

    func clearConversation() {
        turns = []
        partner = ""
    }
}
