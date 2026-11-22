import AVFoundation
import Speech

/// Hears the other person and turns their speech into text, on this iPhone only.
/// If on-device recognition isn't available it says so and never falls back to a server.
/// Paused while Voicebridge is speaking, so it never "hears" its own voice.
@MainActor
final class Listener: ObservableObject {
    @Published private(set) var isOn = false
    @Published private(set) var unavailableReason: String?
    /// Words heard so far in the current utterance (shown live).
    @Published private(set) var partial = ""

    private var recognizer: SFSpeechRecognizer?
    private let engine = AVAudioEngine()
    private let sink = RequestSink()
    private var task: SFSpeechRecognitionTask?
    private var silence: Task<Void, Never>?
    private var onUtterance: ((String) -> Void)?
    private var paused = false
    /// Callbacks from cancelled tasks carry an old generation and are ignored (no restart loops).
    private var generation = 0
    /// An utterance ends after this much silence.
    private let endOfUtterance = Duration.milliseconds(1200)

    func start(onUtterance: @escaping (String) -> Void) async {
        // The phone's language first, then US English — both on-device only.
        recognizer = [Locale.current, Locale(identifier: "en-US")]
            .compactMap { SFSpeechRecognizer(locale: $0) }
            .first { $0.supportsOnDeviceRecognition }
        guard recognizer != nil else {
            unavailableReason = "On-device listening isn't available for this language."
            return
        }
        let speech = await Self.requestSpeechAuthorization()
        guard speech == .authorized else {
            unavailableReason = "Allow speech recognition in Settings to hear the other person."
            return
        }
        try? AVAudioSession.sharedInstance().setActive(true)  // category is set by Speaker
        guard await AVAudioApplication.requestRecordPermission() else {
            unavailableReason = "Allow the microphone in Settings to hear the other person."
            return
        }
        self.onUtterance = onUtterance
        unavailableReason = nil
        isOn = true
        paused = false
        begin()
    }

    func stop() {
        isOn = false
        teardown()
        partial = ""
    }

    /// Stop listening while Voicebridge speaks.
    func pause() {
        guard isOn else { return }
        paused = true
        teardown()
        partial = ""
    }

    func resume() {
        guard isOn, paused else { return }
        paused = false
        begin()
    }

    /// Nonisolated so the permission callback (delivered on a background queue) isn't treated as main-actor code.
    private nonisolated static func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { c in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0) } }
    }

    // MARK: Recognition

    private func begin() {
        guard let recognizer else { return }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true  // never send audio to a server
        request.shouldReportPartialResults = true
        sink.request = request
        generation += 1
        let gen = generation
        // @Sendable: these callbacks arrive on background/audio threads, not the main actor.
        task = recognizer.recognitionTask(with: request) { @Sendable [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let failed = error != nil
            Task { @MainActor in self?.handle(gen: gen, text: text, isFinal: isFinal, failed: failed) }
        }
        if !engine.isRunning {
            let input = engine.inputNode
            input.removeTap(onBus: 0)
            let sink = self.sink
            input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0)) { @Sendable buffer, _ in
                sink.append(buffer)
            }
            engine.prepare()
            do { try engine.start() } catch {
                unavailableReason = "The microphone couldn't start."
                stop()
            }
        }
    }

    private func handle(gen: Int, text: String?, isFinal: Bool, failed: Bool) {
        guard isOn, !paused, gen == generation else { return }
        if let text, !text.isEmpty {
            partial = text
            silence?.cancel()
            silence = Task { [weak self, endOfUtterance] in
                try? await Task.sleep(for: endOfUtterance)
                guard !Task.isCancelled else { return }
                self?.finishUtterance()
            }
        }
        if isFinal { finishUtterance() }
        // Recognition tasks end on their own after a while; start a fresh one.
        else if failed { restartTask() }
    }

    private func finishUtterance() {
        silence?.cancel()
        let text = partial.trimmingCharacters(in: .whitespacesAndNewlines)
        partial = ""
        if !text.isEmpty { onUtterance?(text) }
        restartTask()
    }

    private func restartTask() {
        generation += 1
        task?.cancel()
        task = nil
        sink.request?.endAudio()
        sink.request = nil
        if isOn && !paused { begin() }
    }

    private func teardown() {
        generation += 1
        silence?.cancel()
        task?.cancel()
        task = nil
        sink.request?.endAudio()
        sink.request = nil
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
    }
}

/// Hands microphone buffers (audio thread) to the current recognition request.
private final class RequestSink: @unchecked Sendable {
    private let lock = NSLock()
    private var _request: SFSpeechAudioBufferRecognitionRequest?

    var request: SFSpeechAudioBufferRecognitionRequest? {
        get { lock.withLock { _request } }
        set { lock.withLock { _request = newValue } }
    }

    func append(_ buffer: AVAudioPCMBuffer) { request?.append(buffer) }
}
