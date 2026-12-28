import Foundation

/// Visible 2D joint-angle estimates only. No load, injury or form certification.
enum FormMovement: String, CaseIterable, Identifiable {
    case squat = "Bodyweight squat", pushUp = "Push-up", curl = "Dumbbell biceps curl", shoulderPress = "Dumbbell shoulder press", lunge = "Bodyweight lunge"
    var id: String { rawValue }
    static func match(_ name: String) -> Self? {
        switch ExerciseAlternatives.normalized(name) {
        case "bodyweight squat": return .squat
        case "push up", "push ups", "incline push up": return .pushUp
        case "dumbbell bicep curl", "dumbbell biceps curl", "dumbbell hammer curl": return .curl
        case "dumbbell shoulder press", "seated dumbbell shoulder press": return .shoulderPress
        case "bodyweight lunge", "reverse lunge", "lunge": return .lunge
        default: return nil
        }
    }
    var usesKnee: Bool { self == .squat || self == .lunge }
    var angleLabel: String { usesKnee ? "Knee" : "Elbow" }
    var setup: String { "Place the phone securely, side-on, with your whole body visible. Keep other people out of frame. Use a comfortable range." }
    var guidance: String {
        switch self {
        case .squat: return "Use a comfortable squat depth and steady balance."
        case .pushUp: return "Use a comfortable variation and controlled motion."
        case .curl: return "Use a manageable weight and controlled elbow motion."
        case .shoulderPress: return "Use a comfortable pressing range; avoid forcing overhead motion."
        case .lunge: return "Use a stable stance and a comfortable range."
        }
    }
    /// Presses and push-ups count a complete high-low-high cycle. Shoulder
    /// presses instead begin at a bent elbow. Thresholds are counting heuristics,
    /// never prescribed targets for joint angles or technique.
    var thresholds: (start: Double, end: Double, inverted: Bool) {
        switch self {
        case .squat: return (155, 115, false)
        case .pushUp: return (155, 105, false)
        case .curl: return (150, 80, false)
        case .shoulderPress: return (100, 150, true)
        case .lunge: return (150, 115, false)
        }
    }
}

struct FormRepCounter {
    let movement: FormMovement
    init(movement: FormMovement) { self.movement = movement }
    private enum Phase { case waiting, initial, turned }
    private var phase = Phase.waiting
    private var stable = 0
    private(set) var reps = 0
    mutating func resetTracking() { phase = .waiting; stable = 0 }
    mutating func update(angle: Double?) {
        guard let angle, angle.isFinite, (0...180).contains(angle) else { resetTracking(); return }
        let t = movement.thresholds
        let initial = t.inverted ? angle <= t.start : angle >= t.start
        let turned = t.inverted ? angle >= t.end : angle <= t.end
        switch phase {
        case .waiting:
            stable = initial ? stable + 1 : 0
            if stable >= 2 { phase = .initial; stable = 0 }
        case .initial:
            stable = turned ? stable + 1 : 0
            if stable >= 2 { phase = .turned; stable = 0 }
        case .turned:
            stable = initial ? stable + 1 : 0
            if stable >= 2 { reps += 1; phase = .initial; stable = 0 }
        }
    }
    var observation: String { "Camera estimated \(reps) repetitions for \(movement.rawValue). It cannot certify safe technique or assess pain, load or balance." }
}

/// Describes observable tracking quality and timing, not whether a joint angle
/// is medically safe. Cue limits prevent repetitive or distracting feedback.
struct FormQualityMonitor {
    private var lastRepAt: Date?
    private var lostSince: Date?
    private var lastCue: Date?
    mutating func update(visible: Bool, newRep: Bool, at now: Date) -> String? {
        if !visible {
            lastRepAt = nil
            if lostSince == nil { lostSince = now }
            guard let lostSince, now.timeIntervalSince(lostSince) >= 3 else { return nil }
            guard lastCue.map({ now.timeIntervalSince($0) >= 12 }) ?? true else { return nil }
            lastCue = now
            return "Tracking is uncertain. Pause and reposition the phone before continuing."
        }
        lostSince = nil
        guard newRep else { return nil }
        let previous = lastRepAt; lastRepAt = now
        guard let previous, now.timeIntervalSince(previous) > 0, now.timeIntervalSince(previous) < 1.4,
              lastCue.map({ now.timeIntervalSince($0) >= 12 }) ?? true else { return nil }
        lastCue = now
        return "That estimated rep was quick. Slow the movement down if comfortable."
    }
}
