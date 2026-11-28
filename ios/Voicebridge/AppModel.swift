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
    /// Letters (typing) or Pictures (tapping tiles).
    enum InputMode: String { case letters, pictures }
    @Published var mode: InputMode = .letters {
        didSet { if mode != oldValue { options = []; source = nil; status = ""; refresh() } }
    }
    /// Tiles tapped so far, in order.
    @Published private(set) var tapped: [Tile] = []
    /// Help me understand: the other person's line as key words and one plain sentence.
    @Published private(set) var understood: Understood?
    @Published private(set) var understanding = ""
    /// Pictures Gemini drew for key words (kept on this iPhone as w-<word>); the word being drawn now.
    @Published private(set) var drawnPictures: [String: UIImage] = [:]
    @Published private(set) var drawing = ""
    private var drawFailed: Set<String> = []
    private var drawQueue: Task<Void, Never>?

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
    private var bestQuality: Bool { UserDefaults.standard.bool(forKey: "bestQuality") }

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
        if mode == .pictures { return refreshTiles(id) }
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
        let placeOn = want.place && UserDefaults.standard.bool(forKey: "toolLocation") && Locator.shared.authorized
        let input = PromptInput(typed: message?.body ?? typed, partner: partner, turns: turns,
                                profile: store.data.profile, phrases: quickPhrases, scene: currentScene?.text ?? "",
                                now: want.time || calendarOn || placeOn ? Clock.now() : "", learned: store.data.learned ?? [],
                                words: myWords, bank: ExampleBank.all)  // no events to read: no time for "apt"
        let cloud = cloudSuggestions
        let cloudFirst = cloud && bestQuality
        let log = ToolLog()
        // Best quality: Gemini gets the place as a tool (function calling). On this iPhone the app puts it in the
        // prompt: Apple's model often skipped the tool. Either way the app adds the place if the answer leaves it out.
        let tools: [any FoundationModels.Tool] = placeOn && cloudFirst ? [WhereAmITool(log: log)] : []
        let fullTyped = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        // A time or place may be stated only if its tool actually ran (the model sometimes guesses).
        let checked = { (options: [Option]) -> [Option] in
            let kept = dropUnsupportedFacts(options.filter { !$0.literal }.map(\.text),
                                            calendarOffered: false, calendarRan: false,
                                            placeOffered: placeOn, placeRan: log.didRun("whereAmI"))
            return options.filter { $0.literal || kept.contains($0.text) }
        }
        task = Task { [weak self] in
            // The partner's line arrives whole: replies don't wait for typing to pause.
            if replyTo.isEmpty { try? await Task.sleep(for: .milliseconds(config.debounceMs)) }
            guard !Task.isCancelled else { return }
            var input = input
            var facts: [(fact: String, key: String)] = []  // real details the app adds if the model leaves them out
            // Looked up by the app, not left to the model's choice to call a tool. The place goes before the
            // events: "now" is capped in the prompt.
            if placeOn {
                if let here = await Locator.shared.place() {
                    if !cloudFirst { input.now += ". Here: " + here; log.ran("whereAmI") }  // Best quality: Gemini's tool
                    facts.append(("I'm at \(here).", here.components(separatedBy: ",")[0]))
                } else if !cloudFirst {
                    input.now += ". Place not available."
                }
                guard !Task.isCancelled else { return }
            }
            if calendarOn {
                let events = await CalendarReader.upcoming(days: 7)
                input.now += events.isEmpty ? ". No upcoming events." : ". Upcoming: " + events.map(\.text).joined(separator: "; ")
                if let next = events.first { facts.append((next.text + ".", next.day)) }
                guard !Task.isCancelled else { return }  // spoken or cleared meanwhile: no request, no spinner
            }
            self?.thinking = true
            let r = await Suggester(config: config, cloudAllowed: cloud, cloudFirst: cloudFirst).suggest(input, reply: !replyTo.isEmpty, tools: tools) { [weak self] partial in
                // Shown dimmed until the full answer arrives; only for the newest request.
                guard let self, id == self.requestID, self.thinking else { return }
                self.options = checked(partial)
            }
            // Only the newest request may update the screen.
            guard let self, !Task.isCancelled, id == self.requestID else { return }
            self.thinking = false
            // "tell mna im tird": tiles expand the message, but "Say as typed" stays the full text.
            var final = checked(r.options)
            if r.source != .error {
                for f in facts {
                    let texts = addFact(final.filter { !$0.literal }.map(\.text), fact: f.fact, key: f.key, max: config.candidateCount)
                    final = texts.map { Option(text: $0, literal: false) } + final.filter(\.literal)
                }
            }
            self.options = final.map { o in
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

    var myTiles: [Tile] { store.data.myTiles ?? [] }
    private var myWords: [String] { myTiles.map(\.label) }

    /// Saves a personal tile and its picture (on this iPhone only).
    func addTile(label: String, group: String, image: UIImage) throws {
        let tile = Tile(id: UUID().uuidString.lowercased(), label: label, group: group, builtIn: false)
        try TileFiles.save(image, id: tile.id)
        store.data.myTiles = myTiles + [tile]
        store.save(markEdited: false)
        objectWillChange.send()
    }

    func deleteTile(_ tile: Tile) {
        TileFiles.remove(tile.id)
        store.data.myTiles = myTiles.filter { $0.id != tile.id }
        tapped.removeAll { $0.id == tile.id }
        store.save(markEdited: false)
        refresh()
    }

    func renameTile(_ tile: Tile, to label: String) {
        let label = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !label.isEmpty else { return }
        store.data.myTiles = myTiles.map { $0.id == tile.id ? Tile(id: $0.id, label: label, group: $0.group, builtIn: false) : $0 }
        store.save(markEdited: false)
        objectWillChange.send()
    }

    func tap(_ tile: Tile) { tapped.append(tile); refresh() }
    func removeTapped(at index: Int) { guard tapped.indices.contains(index) else { return }; tapped.remove(at: index); refresh() }
    func clearTapped() { tapped = []; refresh() }

    /// Sentences from the tapped tiles. The request ID guard drops answers for an older strip or the other mode.
    private func refreshTiles(_ id: Int) {
        replying = false
        guard !tapped.isEmpty else {
            options = []; source = nil; status = ""; thinking = false
            return
        }
        // Sentences for the old strip go at once: nothing stale can be tapped while the new ones are made.
        options = []; status = ""; thinking = true
        let config = configStore.config
        let labels = tapped.map(\.label)
        // One answer tile ("yes", "wait") can be said as is.
        let literal = tapped.count == 1 && tapped[0].group == "Answers" ? Option(text: labels[0].capitalized + ".", literal: true) : nil
        let input = PromptInput(typed: "", partner: partner, turns: turns, profile: store.data.profile, phrases: quickPhrases,
                                scene: currentScene?.text ?? "", words: myWords)
        let prompt = buildTilesPrompt(input, labels: labels, config: config)
        let cloud = cloudSuggestions
        let cloudFirst = cloud && bestQuality
        task = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(config.debounceMs))
            guard !Task.isCancelled else { return }
            self?.thinking = true
            let r = await Suggester(config: config, cloudAllowed: cloud, cloudFirst: cloudFirst).suggest(input, prompt: prompt) { [weak self] partial in
                guard let self, id == self.requestID, self.thinking else { return }
                self.options = partial
            }
            guard let self, !Task.isCancelled, id == self.requestID else { return }
            self.thinking = false
            let sentences = r.options.filter { !$0.literal }
            let extra = literal.flatMap { l in sentences.contains { normalize($0.text) == normalize(l.text) } ? nil : l }
            self.options = sentences + (extra.map { [$0] } ?? [])
            if r.urgent && self.tone == .neutral { self.tone = .urgent }
            self.source = r.source
            self.status = r.source == .error ? Self.errorStatus(cloud: cloud) : ""
        }
    }

    private static func errorStatus(cloud: Bool) -> String {
        let device = Suggester.onDeviceStatus
        if !device.available && !cloud {
            return "On-device AI isn't available (\(device.reason)). You can still speak what you typed, or choose Balanced in Settings."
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
        // Sounds like me: remember how this typing was expanded (letters only; not "Say as typed", phrases,
        // replies or texts to carers).
        if mode == .letters, !option.literal, !typed.trimmingCharacters(in: .whitespaces).isEmpty,
           ToolChoice.message(typed, carers: store.data.carers ?? []) == nil {
            store.data.learned = recordLearned(store.data.learned ?? [], typed: typed, chosen: text, max: 50)
        }
        repliedTo = partner  // answered: don't offer replies to that line again
        store.save()
        clearTyped()
        tapped = []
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
        Task { await understand(utterance) }
    }

    // MARK: - Help me understand

    private var helpUnderstand: Bool { UserDefaults.standard.object(forKey: "understand") as? Bool ?? true }

    /// A key word's picture: a built-in or personal tile with that name, a pre-drawn common word, else one Gemini drew earlier.
    func picture(for word: String) -> UIImage? {
        let all = TileCatalog.builtIns + myTiles
        if let id = matchTile(word, tiles: all.map { ($0.id, $0.label) }), let tile = all.first(where: { $0.id == id }) {
            return tile.builtIn ? UIImage(named: "tile-\(tile.id)") : TileFiles.load(tile.id)
        }
        if let common = matchTile(word, tiles: TileCatalog.wordPictures) { return UIImage(named: "tile-\(common)") }
        let id = wordTileId(word)
        if let img = drawnPictures[id] { return img }
        return canDraw(word) ? TileFiles.load(id) : nil
    }

    private func understand(_ line: String) async {
        guard helpUnderstand else { return }
        understanding = line
        let r = await Suggester(config: configStore.config, cloudAllowed: cloudSuggestions,
                                cloudFirst: cloudSuggestions && bestQuality).understand(line)
        guard partner == line else { return }  // they spoke again meanwhile
        understanding = ""
        understood = r
        // Missing pictures: drawn by Gemini in the tile style, one at a time, only when the cloud is allowed.
        guard let r, cloudSuggestions else { return }
        for w in r.words.filter({ picture(for: $0) == nil && canDraw($0) && !drawFailed.contains(wordTileId($0)) }).prefix(3) {
            let previous = drawQueue
            drawQueue = Task { [weak self] in
                await previous?.value
                await self?.draw(w)
            }
        }
    }

    private func draw(_ word: String) async {
        let id = wordTileId(word)
        guard picture(for: word) == nil, !drawFailed.contains(id) else { return }
        drawing = id
        defer { drawing = "" }
        // Gemini's image model is often busy (429): two more tries, 15 s apart, before the word card stays.
        for tries in 0..<3 {
            do {
                let image = try await TileArt.make(label: word, photo: nil, config: configStore.config)
                try? TileFiles.save(image, id: id)
                drawnPictures[id] = image
                return
            } catch TileArt.Failure.busy where tries < 2 {
                try? await Task.sleep(for: .seconds(15))
            } catch {
                break
            }
        }
        drawFailed.insert(id)
    }

    func clearConversation() {
        turns = []
        partner = ""
        understood = nil
        scene = nil
        replyCache = nil
    }
}
