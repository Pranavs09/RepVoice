import Foundation

/// Hysteresis-based movement counter, not a safety/technique assessment.
struct SquatCounter {
    private enum Phase { case waiting, standing, lowered }
    private var phase = Phase.waiting
    private var stable = 0
    private(set) var reps = 0
    mutating func resetTracking() { phase = .waiting; stable = 0 }
    mutating func update(kneeAngle angle: Double?) {
        guard let angle, angle.isFinite, (0...180).contains(angle) else { resetTracking(); return }
        switch phase {
        case .waiting:
            stable = angle >= 155 ? stable + 1 : 0
            if stable >= 2 { phase = .standing; stable = 0 }
        case .standing:
            stable = angle <= 115 ? stable + 1 : 0
            if stable >= 2 { phase = .lowered; stable = 0 }
        case .lowered:
            stable = angle >= 155 ? stable + 1 : 0
            if stable >= 2 { reps += 1; phase = .standing; stable = 0 }
        }
    }
}
