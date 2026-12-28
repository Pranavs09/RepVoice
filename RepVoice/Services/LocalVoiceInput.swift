import Foundation
import Combine
import Speech
import AVFoundation

/// Owns microphone and speech resources. One result is delivered per generation.
@MainActor final class LocalVoiceInput: ObservableObject {
    @Published private(set) var transcript = ""
    @Published private(set) var status = "Voice input stopped."
    var onPartial: (() -> Void)?
    var onResult: ((String?) -> Void)?
    var onFailure: ((String) -> Void)?
    private let engine = AVAudioEngine()
    private let recognizer = SFSpeechRecognizer()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var tapInstalled = false
    private var generation = UUID()
    private var finishing = false
    private var timeout: Task<Void, Never>?

    func start() {
        cancel(deactivateAudio: false)
        let token = generation
        transcript = ""
        status = "Checking on-device speech…"
        guard let recognizer, recognizer.supportsOnDeviceRecognition, recognizer.isAvailable else {
            fail("On-device speech unavailable. Use workout controls."); return
        }
        SFSpeechRecognizer.requestAuthorization { [weak self] authorization in
            DispatchQueue.main.async {
                guard let self, self.generation == token else { return }
                guard authorization == .authorized else { self.fail("Speech permission denied. Check Settings."); return }
                AVAudioApplication.requestRecordPermission { granted in
                    DispatchQueue.main.async {
                        guard self.generation == token else { return }
                        guard granted else { self.fail("Microphone permission denied. Check Settings."); return }
                        self.begin(token)
                    }
                }
            }
        }
    }
    private func begin(_ token: UUID) {
        guard let recognizer, recognizer.supportsOnDeviceRecognition, recognizer.isAvailable else { fail("On-device speech unavailable."); return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP, .duckOthers])
            try session.setActive(true)
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.requiresOnDeviceRecognition = true
            request.shouldReportPartialResults = true
            request.contextualStrings = ["log ten reps", "movement complete", "what's next", "next exercise", "current exercise", "start rest timer", "rest for ninety seconds", "I finished ten reps", "log ten reps at sixty kilograms", "stop coach", "how many sets left", "too heavy", "I am tired", "give me a form tip", "I am ready", "motivate me"]
            self.request = request
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0 && format.channelCount > 0 else { fail("Microphone input unavailable."); return }
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in request.append(buffer) }
            tapInstalled = true
            recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                DispatchQueue.main.async {
                    guard let self, self.generation == token else { return }
                    if let result {
                        let text = result.bestTranscription.formattedString
                        if text != self.transcript { self.transcript = text; self.onPartial?() }
                        if result.isFinal { self.deliver(); return }
                    }
                    if error != nil {
                        // Do not execute commands from an interrupted, non-final recognition task.
                        if self.finishing || self.transcript.isEmpty { self.deliver(allowTranscript: false) }
                        else { self.fail("Recognition interrupted. Restart the coach to continue.") }
                    }
                }
            }
            engine.prepare(); try engine.start()
            status = "Listening on-device."
            timeout = Task { [weak self] in
                try? await Task.sleep(for: .seconds(35))
                guard !Task.isCancelled, let self, self.generation == token else { return }
                self.finishTurn()
            }
        } catch { fail("Could not start microphone: \(error.localizedDescription)") }
    }
    func finishTurn() {
        guard request != nil, !finishing else { return }
        finishing = true; timeout?.cancel(); stopCapture(); request?.endAudio()
        status = "Finishing transcription…"
        let token = generation
        timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, let self, self.generation == token else { return }
            // A non-final transcript is not safe to execute as a workout command.
            self.deliver(allowTranscript: false)
        }
    }
    private func deliver(allowTranscript: Bool = true) {
        let text = allowTranscript ? transcript.trimmingCharacters(in: .whitespacesAndNewlines) : ""
        cancel(deactivateAudio: false); status = text.isEmpty ? "No complete speech recognized." : "Transcription complete."
        onResult?(text.isEmpty ? nil : text)
    }
    func cancel(deactivateAudio: Bool = true) {
        generation = UUID(); finishing = false; timeout?.cancel(); timeout = nil
        stopCapture(); request?.endAudio(); recognitionTask?.cancel(); request = nil; recognitionTask = nil
        if deactivateAudio { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
        status = "Voice input stopped."
    }
    private func stopCapture() {
        if engine.isRunning { engine.stop() }
        if tapInstalled { engine.inputNode.removeTap(onBus: 0); tapInstalled = false }
    }
    private func fail(_ message: String) { cancel(); status = message; onFailure?(message) }
}
