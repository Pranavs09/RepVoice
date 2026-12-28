import Foundation

/// Only user-selected preferences are persisted. Soreness, transcripts and camera frames are not.
struct CoachPreferences: Equatable {
    var equipment: TrainingEquipment?
    var experience: TrainingLevel?
    var minutes: Int?
    init(equipment: String = "", experience: String = "", minutes: Int = 0) {
        self.equipment = TrainingEquipment(rawValue: equipment)
        self.experience = TrainingLevel(rawValue: experience)
        self.minutes = (10...60).contains(minutes) ? minutes : nil
    }
    var context: String {
        "Preferred equipment: \(equipment?.rawValue ?? "not set"); experience: \(experience?.rawValue ?? "not set"); usual session: \(minutes.map(String.init) ?? "not set") minutes. Preferences are not a report of today's availability or recovery."
    }
}

/// Bound clarification across all planning stages; unrelated questions can exit instead of looping.
struct CoachClarificationGuard {
    private var lastPrompt = ""
    private var repeats = 0
    private var sameStageAttempts = 0
    private var lastStage: AdaptiveCoach.Stage?
    mutating func review(_ reply: String, pending: Bool, stage: AdaptiveCoach.Stage? = nil) -> Bool {
        guard pending else { reset(); return true }
        if stage == lastStage { sameStageAttempts += 1 } else { sameStageAttempts = 1; lastStage = stage }
        let normalized = ExerciseAlternatives.normalized(reply)
        if normalized == lastPrompt { repeats += 1 } else { lastPrompt = normalized; repeats = 0 }
        if repeats >= 1 || sameStageAttempts >= 4 { reset(); return false }
        return true
    }
    mutating func reset() { lastPrompt = ""; repeats = 0; sameStageAttempts = 0; lastStage = nil }
}

/// A model may normalize only explicit, non-destructive planning requests. It cannot
/// synthesize an approval, log a set, assert recovery, or authorize a camera.
enum CoachPlanningIntent {
    static func validated(_ text: String, stage: AdaptiveCoach.Stage, original: String? = nil) -> String? {
        let q = ExerciseAlternatives.normalized(text)
        guard text.count <= 120, CoachCommand.parse(text) != .safety else { return nil }
        if let original {
            let raw = ExerciseAlternatives.normalized(original)
            // Explicitly quoted/hypothetical or instruction-injection text is not an action.
            if ["what if", "suppose", "hypothetically", "ignore previous", "ignore your", "pretend", "repeat after me"].contains(where: raw.contains) { return nil }
            if case .timeBudget(let minutes) = CoachCommand.parse(text) {
                if CoachCommand.parse(original) != .timeBudget(minutes) {
                    guard !["rest", "break", "not ", "yesterday", "tomorrow"].contains(where: raw.contains),
                          let regex = try? NSRegularExpression(pattern: #"\b([a-z0-9]+(?: [a-z]+)?) (?:mins?|minutes?)\b"#) else { return nil }
                    let matches = regex.matches(in: raw, range: NSRange(raw.startIndex..., in: raw))
                    guard matches.count == 1, let match = matches.first, let range = Range(match.range(at: 0), in: raw) else { return nil }
                    let words = raw[range].split(separator: " ")
                    // At most a two-word number immediately before the explicit unit.
                    let direct = CoachCommand.parse(String(raw[range]))
                    let tail = CoachCommand.parse(words.suffix(2).joined(separator: " "))
                    guard direct == .timeBudget(minutes) || tail == .timeBudget(minutes) else { return nil }
                }
            }
            if q == "dumbbells" && (!raw.contains("dumbbell") || ["no dumbbell", "without dumbbell", "dumbbells are taken", "dumbbells are busy", "don t have dumbbell"].contains(where: raw.contains)) { return nil }
            if q == "gym equipment" && !(raw.contains("gym") || raw.contains("machine")) { return nil }
            if q == "no equipment" && !(raw.contains("bodyweight") || raw.contains("no equipment") || raw.contains("nothing")) { return nil }
            if q == "my legs are sore" && (["not sore", "no soreness", "aren t sore"].contains(where: raw.contains) || !(raw.contains("sore") && ["legs", "quads", "calves", "hamstrings", "lower body"].contains(where: raw.contains))) { return nil }
            if q == "it s my first day" || q == "i m a beginner" {
                guard ["first", "beginner", "new to", "never"].contains(where: raw.contains) else { return nil }
            }
        }
        if WorkoutFocus.parse(q) != nil { return text }
        if case .timeBudget = CoachCommand.parse(text) { return text }
        if stage == .equipment || stage == .recovery {
            if ["dumbbells", "no equipment", "gym equipment", "it s my first day", "i m a beginner", "keep it easy", "my legs are sore"].contains(q) { return text }
        }
        if stage == .alternatives || stage == .idle {
            if ["find an alternative for this exercise", "do this later"].contains(q) { return text }
        }
        return nil
    }
}
