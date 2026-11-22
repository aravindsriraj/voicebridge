import AVFoundation
import VoicebridgeCore

/// Speaks the sentence the user chose. On-device: the user's Apple Personal Voice when authorised,
/// otherwise the system voice; tones are applied as rate/pitch changes.
@MainActor
final class Speaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    /// The sentence being spoken and the word currently being spoken (for the read-along line).
    @Published private(set) var nowSpeaking: String?
    @Published private(set) var spokenRange: NSRange?

    private let synth = AVSpeechSynthesizer()
    private var personalVoice: AVSpeechSynthesisVoice?
    /// One continuation per utterance, so a cancelled utterance never resumes the next one.
    private var pending: [ObjectIdentifier: CheckedContinuation<Void, Never>] = [:]

    var hasPersonalVoice: Bool { personalVoice != nil }

    override init() {
        super.init()
        synth.delegate = self
        // Play and record: speech output while the mic (Task 6) can listen to the partner.
        try? AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default,
                                                         options: [.defaultToSpeaker, .allowBluetoothA2DP])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    func requestPersonalVoice() async {
        let status = await AVSpeechSynthesizer.requestPersonalVoiceAuthorization()
        guard status == .authorized else { return }
        personalVoice = AVSpeechSynthesisVoice.speechVoices().first { $0.voiceTraits.contains(.isPersonalVoice) }
    }

    /// Returns when the sentence has finished (or was cancelled by a newer one).
    func speak(_ text: String, tone: Tone) async {
        let path = voicePath(tone: tone, hasPersonalVoice: hasPersonalVoice, cloudVoiceOn: false, online: false)
        let u = AVSpeechUtterance(string: text)
        u.voice = personalVoice ?? AVSpeechSynthesisVoice(language: AVSpeechSynthesisVoice.currentLanguageCode())
        if path == .localTone {
            let p = toneProsody(tone)
            u.rate = Float(Double(AVSpeechUtteranceDefaultSpeechRate) * p.rate)
            u.pitchMultiplier = Float(p.pitch)
        }
        synth.stopSpeaking(at: .immediate)
        nowSpeaking = text
        spokenRange = nil
        await withCheckedContinuation { c in
            pending[ObjectIdentifier(u)] = c
            synth.speak(u)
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
