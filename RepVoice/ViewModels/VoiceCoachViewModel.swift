import Foundation
import Combine
import AVFoundation

/// Foreground, turn-based hands-free coach. Only final recognition results can mutate a workout.
@MainActor final class VoiceCoachViewModel: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published private(set) var active = false
    @Published private(set) var status = "Start once to talk hands-free."
    @Published private(set) var transcript = ""
    @Published private(set) var reply = ""
    private let input = LocalVoiceInput()
    private let speaker = AVSpeechSynthesizer()
    private var subscriptions = Set<AnyCancellable>()
    private var session: WorkoutSessionViewModel?
    private var pending: Task<Void, Never>?
    private var silence: Task<Void, Never>?
    private var thinkingTimeout: Task<Void, Never>?
    private var lastCameraCue = Date.distantPast
    private var utteranceID: ObjectIdentifier?
    private var generation = UUID()
    private var lastSpeech = Date()
    private var restSubscription: AnyCancellable?
    private var pendingRestCue: String?
    private var listening = false
    private var automaticRest = true
    private var stopAfterReply = false

    override init() {
        super.init()
        speaker.delegate = self
        speaker.usesApplicationAudioSession = true
        input.$transcript.sink { [weak self] in self?.transcript = $0 }.store(in: &subscriptions)
        input.$status.sink { [weak self] in self?.status = $0 }.store(in: &subscriptions)
        input.onPartial = { [weak self] in self?.debounce() }
        input.onResult = { [weak self] text in self?.received(text) }
        input.onFailure = { [weak self] error in self?.stop(message: error) }
    }
    func start(with session: WorkoutSessionViewModel, automaticRest: Bool = true, askTarget: Bool = false) {
        guard !active, session.session.startedAt != nil else { return }
        speaker.stopSpeaking(at: .immediate)
        speaker.usesApplicationAudioSession = true
        session.enableVoiceCoaching()
        transcript = ""; reply = ""
        self.session = session; self.automaticRest = automaticRest; generation = UUID(); active = true; lastSpeech = Date(); stopAfterReply = false
        restSubscription = Publishers.Merge(session.restFinished, session.activityFinished).sink { [weak self] cue in self?.restExpired(cue) }
        let name = UserDefaults.standard.string(forKey: "repvoice.preferredName") ?? ""
        speak(session.openingGreeting(name: name, askTarget: askTarget))
    }
    /// Invalidate the old audio turn before a touch command changes workout state.
    func performManual(_ operation: () -> String) {
        guard active else { _ = operation(); return }
        generation = UUID(); pending?.cancel(); thinkingTimeout?.cancel(); silence?.cancel(); pendingRestCue = nil
        utteranceID = nil; stopAfterReply = false; listening = false
        speaker.stopSpeaking(at: .immediate); input.cancel(deactivateAudio: false)
        speak(operation())
    }
    func stop(message: String = "Voice coach stopped.") {
        guard active else { return } // A manual workout must not change the system audio session.
        active = false; generation = UUID(); pending?.cancel(); thinkingTimeout?.cancel(); silence?.cancel(); utteranceID = nil; stopAfterReply = false
        restSubscription?.cancel(); restSubscription = nil; pendingRestCue = nil; listening = false
        speaker.stopSpeaking(at: .immediate); input.cancel(); session = nil; status = message
    }
    /// One spoken summary, without opening or restarting microphone capture.
    func speakSummary(_ text: String) {
        guard !active else { return }
        speaker.stopSpeaking(at: .immediate)
        speaker.usesApplicationAudioSession = false
        speaker.speak(AVSpeechUtterance(string: text))
    }
    private func debounce() {
        silence?.cancel()
        let token = generation
        silence = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.7))
            guard !Task.isCancelled, let self, self.active, self.generation == token else { return }
            self.input.finishTurn()
        }
    }
    private func received(_ text: String?) {
        silence?.cancel(); listening = false
        guard active, let session else { return }
        guard let text else {
            if Date().timeIntervalSince(lastSpeech) >= 600 { stop(message: "Coach paused after ten minutes without a complete command. Tap to restart.") }
            else if let cue = pendingRestCue { pendingRestCue = nil; speak(cue) }
            else { resume(after: .seconds(0.7)) }
            return
        }
        lastSpeech = Date()
        // A newer workout command takes precedence over a stale rest reminder.
        pendingRestCue = nil
        let command = CoachCommand.parse(text)
        if command == .stop || command == .safety { stopAfterReply = true }
        let token = generation
        status = CoachAnswerService.available ? "Thinking on-device…" : "Preparing offline guidance…"
        thinkingTimeout?.cancel()
        thinkingTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(12))
            guard !Task.isCancelled, let self, self.active, self.generation == token else { return }
            self.generation = UUID(); self.pending?.cancel(); session.resetAgent()
            self.speak(session.routeUserText(text, autoRest: self.automaticRest) ?? "The local AI is taking too long. I haven't changed your workout. Please try again.")
        }
        pending = Task { [weak self] in
            let answer = await session.handleUserText(text, autoRest: self?.automaticRest ?? false)
            guard !Task.isCancelled, let self, self.active, self.generation == token else { return }
            self.speak(answer)
        }
    }
    /// Camera cues share the coach's existing audio channel; never interrupt
    /// ongoing speech or a partially recognized user request.
    func measuredCue(_ cue: String) {
        guard active, listening, input.transcript.isEmpty, utteranceID == nil, Date().timeIntervalSince(lastCameraCue) >= 6 else { return }
        lastCameraCue = Date(); pending?.cancel(); speak(cue)
    }

    private func speak(_ text: String) {
        guard active else { return }
        thinkingTimeout?.cancel(); listening = false; silence?.cancel(); input.cancel(deactivateAudio: false); reply = text; status = "Speaking · microphone paused"
        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP, .duckOthers])
            try audio.setActive(true)
            let utterance = AVSpeechUtterance(string: text)
            utterance.rate = AVSpeechUtteranceDefaultSpeechRate
            utteranceID = ObjectIdentifier(utterance)
            speaker.speak(utterance)
            // A missed synthesis callback must not leave an invisible active session.
            let token = generation
            pending = Task { [weak self] in
                try? await Task.sleep(for: .seconds(45))
                guard !Task.isCancelled, let self, self.generation == token, self.utteranceID != nil else { return }
                self.stop(message: "Speech did not finish. Restart the coach.")
            }
        } catch { stop(message: "Audio output unavailable. Use the on-screen controls.") }
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let identifier = ObjectIdentifier(utterance)
        Task { @MainActor [weak self] in self?.finished(identifier) }
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let identifier = ObjectIdentifier(utterance)
        Task { @MainActor [weak self] in
            guard let self, self.utteranceID == identifier else { return }
            self.stop(message: "Audio interrupted. Restart the coach.")
        }
    }
    private func finished(_ identifier: ObjectIdentifier) {
        guard active, utteranceID == identifier else { return }
        utteranceID = nil; pending?.cancel()
        if stopAfterReply { stop(); return }
        if let cue = pendingRestCue { pendingRestCue = nil; speak(cue); return }
        resume(after: .seconds(0.65))
    }
    private func restExpired(_ cue: String) {
        guard active, !stopAfterReply else { return }
        // Never cut off an utterance or a user's partially recognized command.
        if listening && input.transcript.isEmpty {
            pending?.cancel(); speak(cue)
        } else { pendingRestCue = cue }
    }
    private func resume(after delay: Duration) {
        let token = generation
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self, self.active, self.generation == token else { return }
            if let cue = self.pendingRestCue { self.pendingRestCue = nil; self.speak(cue); return }
            self.listening = true; self.input.start()
        }
    }
}
