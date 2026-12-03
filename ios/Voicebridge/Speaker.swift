import AVFoundation
import FirebaseAILogic
import Network
import VoicebridgeCore

/// Speaks the sentence the user chose.
/// - On-device (default): the user's Apple Personal Voice when authorised, otherwise the system voice;
///   tones are rate/pitch changes.
/// - Cloud (only if "Expressive cloud voice" is on, online, and no Personal Voice): a natural Gemini TTS
///   voice speaking exactly the chosen sentence. Tone is applied on the phone (pitch/speed), never as
///   text: TTS models read tone instructions aloud or change words (see eval/README.md).
///   Any failure or a 6 s wait falls back on-device, so speech is never silent.
@MainActor
final class Speaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    /// The sentence being spoken and the word currently being spoken (for the read-along line).
    @Published private(set) var nowSpeaking: String?
    @Published private(set) var spokenRange: NSRange?
    /// The last sentence was spoken with the cloud voice.
    @Published private(set) var usedCloudVoice = false

    private let synth = AVSpeechSynthesizer()
    private var personalVoice: AVSpeechSynthesisVoice?
    /// One continuation per utterance, so a cancelled utterance never resumes the next one.
    private var pending: [ObjectIdentifier: CheckedContinuation<Void, Never>] = [:]
    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let timePitch = AVAudioUnitTimePitch()
    private var playback: ObjectIdentifier?
    private var online = true
    private let pathMonitor = NWPathMonitor()
    private let cloudTimeout = Duration.seconds(6)
    /// Bumped by each speak(): an older call that finishes late must not play or report.
    private var generation = 0

    var hasPersonalVoice: Bool { personalVoice != nil }

    override init() {
        super.init()
        synth.delegate = self
        engine.attach(playerNode)
        engine.attach(timePitch)
        // Play and record: speech output while the mic can listen to the partner.
        try? AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default,
                                                         options: [.defaultToSpeaker, .allowBluetoothA2DP])
        pathMonitor.pathUpdateHandler = { @Sendable [weak self] path in
            let up = path.status == .satisfied
            Task { @MainActor in self?.online = up }
        }
        pathMonitor.start(queue: DispatchQueue(label: "voicebridge.network"))
    }

    func requestPersonalVoice() async {
        let status = await AVSpeechSynthesizer.requestPersonalVoiceAuthorization()
        guard status == .authorized else { return }
        personalVoice = AVSpeechSynthesisVoice.speechVoices().first { $0.voiceTraits.contains(.isPersonalVoice) }
    }

    /// Returns true when this sentence finished; false when a newer speak() superseded it
    /// (the caller then leaves the listener and the speaking state to the newer one).
    @discardableResult
    func speak(_ text: String, tone: Tone, config: AppConfig, cloudVoiceOn: Bool) async -> Bool {
        stopAll()
        generation += 1
        let mine = generation
        try? AVAudioSession.sharedInstance().setActive(true)  // on use, not at launch: don't stop other audio early
        nowSpeaking = text
        spokenRange = nil
        usedCloudVoice = false
        let path = voicePath(tone: tone, hasPersonalVoice: hasPersonalVoice, cloudVoiceOn: cloudVoiceOn, online: online)
        if path == .cloud {
            let played = await speakCloud(text, tone: tone, config: config) { [weak self] in self?.generation == mine }
            guard generation == mine else { return false }
            if played {
                usedCloudVoice = true
                return true
            }
        }
        await speakLocal(text, tone: tone, applyTone: path != .local)
        return generation == mine
    }

    // MARK: On-device

    private func speakLocal(_ text: String, tone: Tone, applyTone: Bool) async {
        let u = AVSpeechUtterance(string: text)
        u.voice = personalVoice ?? AVSpeechSynthesisVoice(language: AVSpeechSynthesisVoice.currentLanguageCode())
        if applyTone {
            let p = toneProsody(tone)
            u.rate = Float(Double(AVSpeechUtteranceDefaultSpeechRate) * p.rate)
            u.pitchMultiplier = Float(p.pitch)
        }
        await withCheckedContinuation { c in
            pending[ObjectIdentifier(u)] = c
            synth.speak(u)
        }
    }

    // MARK: Cloud (Gemini TTS via Firebase AI Logic)

    /// Returns false (and has played nothing) if the cloud voice failed, so the caller speaks on-device.
    private func speakCloud(_ text: String, tone: Tone, config: AppConfig, current: () -> Bool) async -> Bool {
        let ai = FirebaseAI.firebaseAI(backend: .agentPlatform(location: "global"), useLimitedUseAppCheckTokens: true)
        let model = ai.generativeModel(
            modelName: config.ttsModel,
            generationConfig: GenerationConfig(responseModalities: [.audio],
                                               speechConfig: SpeechConfig(voiceName: config.ttsVoice)))
        // The exact sentence only: any instruction text gets spoken or changes the words.
        let work = Task { try await model.generateContent(text) }
        let timer = Task { [cloudTimeout] in
            try? await Task.sleep(for: cloudTimeout)
            work.cancel()
        }
        defer { timer.cancel() }
        guard let response = try? await work.value,
              let part = response.candidates.first?.content.parts.compactMap({ $0 as? InlineDataPart }).first,
              current()  // a newer sentence started meanwhile
        else { return false }
        let audio = part.mimeType.contains("wav") ? part.data : Self.wav(fromPCM: part.data, mimeType: part.mimeType)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("voicebridge-tts.wav")
        guard (try? audio.write(to: url)) != nil, let file = try? AVAudioFile(forReading: url), current() else { return false }
        // Tone on the phone: pitch (cents) and speed — never the words.
        let p = toneProsody(tone)
        timePitch.pitch = Float(1200 * log2(p.pitch))
        timePitch.rate = Float(p.rate)
        engine.connect(playerNode, to: timePitch, format: file.processingFormat)
        engine.connect(timePitch, to: engine.mainMixerNode, format: file.processingFormat)
        guard (try? engine.start()) != nil else { return false }
        let id = ObjectIdentifier(file)
        playback = id
        await withCheckedContinuation { c in
            pending[id] = c
            playerNode.scheduleFile(file, at: nil, completionCallbackType: .dataPlayedBack) { @Sendable [weak self] _ in
                Task { @MainActor in self?.finished(id) }
            }
            playerNode.play()
        }
        return true
    }

    /// Wraps raw 16-bit mono PCM (e.g. `audio/L16;rate=24000`) in a WAV header.
    static func wav(fromPCM pcm: Data, mimeType: String) -> Data {
        let rate = mimeType.split(separator: ";").compactMap { part -> Int? in
            let kv = part.split(separator: "=")
            return kv.count == 2 && kv[0].trimmingCharacters(in: .whitespaces) == "rate" ? Int(kv[1]) : nil
        }.first ?? 24000
        var h = Data()
        func u32(_ v: Int) { var x = UInt32(v).littleEndian; h.append(Data(bytes: &x, count: 4)) }
        func u16(_ v: Int) { var x = UInt16(v).littleEndian; h.append(Data(bytes: &x, count: 2)) }
        h.append("RIFF".data(using: .ascii)!); u32(36 + pcm.count); h.append("WAVE".data(using: .ascii)!)
        h.append("fmt ".data(using: .ascii)!); u32(16); u16(1); u16(1); u32(rate); u32(rate * 2); u16(2); u16(16)
        h.append("data".data(using: .ascii)!); u32(pcm.count)
        return h + pcm
    }

    // MARK: Completion

    private func stopAll() {
        synth.stopSpeaking(at: .immediate)
        if let playback {
            playerNode.stop()
            finished(playback)
            self.playback = nil
        }
    }

    private func finished(_ id: ObjectIdentifier) {
        pending.removeValue(forKey: id)?.resume()
        if pending.isEmpty { spokenRange = nil }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, willSpeakRangeOfSpeechString range: NSRange,
                                       utterance: AVSpeechUtterance) {
        Task { @MainActor in self.spokenRange = range }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        let id = ObjectIdentifier(u)
        Task { @MainActor in self.finished(id) }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) {
        let id = ObjectIdentifier(u)
        Task { @MainActor in self.finished(id) }
    }
}
