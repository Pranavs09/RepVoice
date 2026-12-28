import Foundation
import Combine
import AVFoundation

@MainActor final class SquatFormViewModel: ObservableObject {
    @Published private(set) var active = false
    @Published private(set) var status = "Place the iPhone securely at about hip height, side-on."
    @Published private(set) var angle: Double?
    @Published private(set) var counter = FormRepCounter(movement: .squat)
    @Published var announceReps = false
    @Published private(set) var feedback: String?
    private var quality = FormQualityMonitor()
    private var ownsAudio = false
    private var camera: CameraPoseService?
    var sharedAudio = false
    var onMeasuredCue: ((String) -> Void)?
    var onObservation: ((String) -> Void)?
    private var generation = UUID()
    private let speaker = AVSpeechSynthesizer()
    var captureSession: AVCaptureSession? { camera?.session }
    func start(movement: FormMovement = .squat) {
        guard !active else { return }
        active = true; generation = UUID(); let token = generation; status = "Checking camera permission…"
        Task {
            let allowed = await AVCaptureDevice.requestAccess(for: .video)
            guard active, generation == token else { return }
            guard allowed else { active = false; status = "Camera permission denied. Use Settings to allow access."; return }
            counter = FormRepCounter(movement: movement); angle = nil; feedback = nil; quality = FormQualityMonitor()
            camera = CameraPoseService(usesKnee: movement.usesKnee, onAngle: { [weak self] angle in
                Task { @MainActor in guard let self, self.active, self.generation == token else { return }; self.receive(angle) }
            }, onStatus: { [weak self] status in
                Task { @MainActor in guard let self, self.generation == token else { return }; self.status = status; if !status.hasPrefix("Camera active") { self.stop(keepStatus: true) } }
            })
            camera?.start(); objectWillChange.send()
        }
    }
    func stop(keepStatus: Bool = false) {
        generation = UUID(); active = false; camera?.stop(); camera = nil; onMeasuredCue = nil; onObservation = nil; speaker.stopSpeaking(at: .immediate); if ownsAudio { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation); ownsAudio = false }; angle = nil; counter.resetTracking()
        if !keepStatus { status = "Camera stopped. No video was saved." }
    }
    func clearEstimate() {
        guard !active else { return }
        counter = FormRepCounter(movement: counter.movement); angle = nil; feedback = nil; quality = FormQualityMonitor()
    }
    private func receive(_ angle: Double?) {
        self.angle = angle; let before = counter.reps; counter.update(angle: angle)
        let newRep = counter.reps > before
        let cue = quality.update(visible: angle != nil, newRep: newRep, at: Date())
        if let cue { feedback = cue }
        if newRep { onObservation?(counter.observation + (cue.map { " " + $0 } ?? "")) }
        guard announceReps else { return }
        let spoken = cue ?? (newRep ? "Estimated rep \(counter.reps)." : nil)
        guard let spoken else { return }
        if sharedAudio { onMeasuredCue?(spoken); return }
        guard !speaker.isSpeaking else { return }
        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers]); try audio.setActive(true); ownsAudio = true
            speaker.speak(AVSpeechUtterance(string: spoken))
        } catch { feedback = "Audio cue unavailable. Read the on-screen feedback." }
    }
}
