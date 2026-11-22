import AVFoundation
import FirebaseAILogic
import Network
import VoicebridgeCore

/// Speaks the sentence the user chose.
/// - On-device (default): the user's Apple Personal Voice when authorised, otherwise the system voice;
///   tones are rate/pitch changes.
/// - Cloud (only if "Expressive cloud voice" is on, online, and no Personal Voice): Gemini TTS with a
///   tone direction. Only the chosen sentence is sent. Any failure or a 6 s wait falls back on-device,
///   so speech is never silent.
@MainActor
final class Speaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    /// The sentence being spoken and the word currently being spoken (for the read-along line).
    @Published private(set) var nowSpeaking: String?
    @Published private(set) var spokenRange: NSRange?
    /// The last sentence was spoken with the cloud voice.
    @Published private(set) var usedCloudVoice = false

    private let synth = AVSpeechSynthesizer()
    private var personalVoice: AVSpeechSynthesisVoice?
    /// One continuation per utterance, so a cancelled utterance never resumes the next one.
    private var pending: [ObjectIdentifier: CheckedContinuation<Void, Never>] = [:]
    private var player: AVAudioPlayer?
    private var online = true
    private let pathMonitor = NWPathMonitor()
    private let cloudTimeout = Duration.seconds(6)

    var hasPersonalVoice: Bool { personalVoice != nil }

    override init() {
        super.init()
        synth.delegate = self
        // Play and record: speech output while the mic can listen to the partner.
        try? AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default,
                                                         options: [.defaultToSpeaker, .allowBluetoothA2DP])
        try? AVAudioSession.sharedInstance().setActive(true)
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

    /// Returns when the sentence has finished (or was cancelled by a newer one).
    func speak(_ text: String, tone: Tone, config: AppConfig, cloudVoiceOn: Bool) async {
        stopAll()
        nowSpeaking = text
        spokenRange = nil
        usedCloudVoice = false
        let path = voicePath(tone: tone, hasPersonalVoice: hasPersonalVoice, cloudVoiceOn: cloudVoiceOn, online: online)
        if path == .cloud, await speakCloud(text, tone: tone, config: config) {
            usedCloudVoice = true
            return
        }
        await speakLocal(text, tone: tone, applyTone: path != .local)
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
    private func speakCloud(_ text: String, tone: Tone, config: AppConfig) async -> Bool {
        let ai = FirebaseAI.firebaseAI(backend: .agentPlatform(location: "global"))
        let model = ai.generativeModel(
            modelName: config.ttsModel,
            generationConfig: GenerationConfig(responseModalities: [.audio],
                                               speechConfig: SpeechConfig(voiceName: config.ttsVoice)))
        let work = Task { try await model.generateContent(ttsPrompt(text, tone)) }
        let timer = Task { [cloudTimeout] in
            try? await Task.sleep(for: cloudTimeout)
            work.cancel()
        }
        defer { timer.cancel() }
        guard let response = try? await work.value,
              let part = response.candidates.first?.content.parts.compactMap({ $0 as? InlineDataPart }).first,
              nowSpeaking == text  // a newer sentence started meanwhile
        else { return false }
        let audio = part.mimeType.contains("wav") ? part.data : Self.wav(fromPCM: part.data, mimeType: part.mimeType)
        guard let player = try? AVAudioPlayer(data: audio) else { return false }
        player.delegate = self
        self.player = player
        await withCheckedContinuation { c in
            pending[ObjectIdentifier(player)] = c
            if !player.play() { finished(ObjectIdentifier(player)) }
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
        if let player {
            player.stop()
            finished(ObjectIdentifier(player))
            self.player = nil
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

    nonisolated func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully flag: Bool) {
        let id = ObjectIdentifier(p)
        Task { @MainActor in self.finished(id) }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ p: AVAudioPlayer, error: Error?) {
        let id = ObjectIdentifier(p)
        Task { @MainActor in self.finished(id) }
    }
}
