import Foundation

/// Explicit workout choice, independent of whether the voice engine is running.
enum WorkoutCoachingMode: Equatable {
    case manual, voice
    var showsVoiceControls: Bool { self == .voice }
    func callActionTitle(isActive: Bool) -> String {
        if self == .manual { return "Enable voice coaching" }
        return isActive ? "End coaching call" : "Resume coaching call"
    }
}

/// Pure state machine: voice and touch share exactly the same workout state.
struct WorkoutSession {
    private(set) var plan: WorkoutPlan
    private(set) var startedAt: Date?
    private(set) var coachingMode: WorkoutCoachingMode = .manual
    private(set) var cursor = 0
    private(set) var completed: Set<UUID> = []
    private(set) var skipped: Set<UUID> = []
    private(set) var repSets: [UUID: [Int]] = [:]
    private(set) var weightSets: [UUID: [Double?]] = [:]
    private(set) var restUntil: Date?
    private(set) var activityUntil: Date?
    private(set) var timeBudgetUntil: Date?
    func remainingBudgetMinutes(at now: Date = Date()) -> Int? { timeBudgetUntil.map { max(0, Int(ceil($0.timeIntervalSince(now) / 60))) } }
    mutating func setTimeBudget(_ minutes: Int, at now: Date = Date()) -> String {
        guard startedAt != nil, (1...180).contains(minutes) else { return "Start a workout and tell me how many minutes you have." }
        timeBudgetUntil = now.addingTimeInterval(Double(minutes) * 60)
        return TrainerGuidance.timeLimited(self, minutes: minutes)
    }
    var current: Exercise? { plan.exercises.indices.contains(cursor) ? plan.exercises[cursor] : nil }
    var targetSets: Int? {
        guard let prescription = current?.prescription,
              let range = prescription.range(of: #"^\d+"#, options: .regularExpression),
              prescription.lowercased().contains("set"), prescription.lowercased().contains("rep") || prescription.lowercased().contains("per side") else { return nil }
        return Int(prescription[range])
    }
    /// Only single, explicitly timed movements; never guess a duration from a multi-set prescription.
    var targetActivitySeconds: Int? {
        guard let text = current?.prescription.lowercased(),
              let match = text.range(of: #"^\d+\s+(?:minutes?|seconds?)\b"#, options: .regularExpression) else { return nil }
        let parts = text[match].split(separator: " ")
        guard let first = parts.first, let count = Int(first), (1...3600).contains(count), let unit = parts.last else { return nil }
        let seconds = count * (unit.hasPrefix("minute") ? 60 : 1)
        return (1...3600).contains(seconds) ? seconds : nil
    }
    var nextMovement: Exercise? { plan.exercises.indices.contains(cursor + 1) ? plan.exercises[cursor + 1] : nil }
    var currentCue: String {
        guard startedAt != nil else { return "Start the session first." }
        guard let current else { return "You have reached the end of your plan. Review and save your workout." }
        if targetActivitySeconds != nil { return "\(current.name). \(current.prescription). " + (coachingMode == .voice ? "Say ready to start the movement timer." : "Tap Start movement timer when ready.") }
        return "\(current.name). \(current.prescription). \(repSets[current.id, default: []].count) sets recorded."
    }
    var remainingCue: String {
        guard let current else { return "You’ve reached the end of the plan. Review and save your work." }
        let count = repSets[current.id, default: []].count
        if let targetSets { return "You’ve logged \(count) of \(targetSets) planned sets for \(current.name). \(max(0, targetSets - count)) sets left. \(current.prescription)." }
        return "Current movement: \(current.name). Target: \(current.prescription). Mark it complete when done." 
    }
    var trainerContext: String {
        "Plan: \(plan.title). Movement \(min(cursor + 1, plan.exercises.count)) of \(plan.exercises.count). \(remainingCue) Next movement: \(nextMovement?.name ?? "none"). Rest active: \(restUntil != nil). Total recorded sets: \(repSets.values.reduce(0) { $0 + $1.count }). Remaining time budget: \(remainingBudgetMinutes().map { "\($0) minutes" } ?? "not set")."
    }
    var canSave: Bool { startedAt != nil && (!completed.isEmpty || !repSets.isEmpty) }
    var recordedExercises: [Exercise] {
        plan.exercises.filter { completed.contains($0.id) || repSets[$0.id] != nil }.map { exercise in
            var item = exercise; item.loggedSets = repSets[exercise.id]; item.loggedWeightsKg = weightSets[exercise.id]; return item
        }
    }
    mutating func start(at date: Date = Date(), coachingMode: WorkoutCoachingMode = .manual) {
        guard startedAt == nil else { return }
        startedAt = date; self.coachingMode = coachingMode
    }
    mutating func enableVoiceCoaching() {
        guard startedAt != nil else { return }
        coachingMode = .voice
    }
    mutating func log(_ reps: Int, weightKg: Double? = nil) -> String {
        guard startedAt != nil else { return "Start the session first." }
        guard (1...100).contains(reps) else { return "Enter between one and one hundred reps." }
        guard let current else { return "No current movement. Review and save your workout." }
        if targetActivitySeconds != nil { return "This is a timed movement. Start its timer, or mark it complete after you finish." }
        if let weightKg, !weightKg.isFinite || !(0...500).contains(weightKg) { return "Enter a valid recorded load between zero and five hundred kilograms." }
        repSets[current.id, default: []].append(reps)
        weightSets[current.id, default: []].append(weightKg)
        let count = repSets[current.id, default: []].count
        let prefix = "Recorded \(reps) reps for \(current.name). Set \(count)."
        if let targetSets, count >= targetSets {
            restUntil = nil
            if coachingMode == .manual {
                return prefix + " Planned sets logged. " + (nextMovement.map { "Next is \($0.name). Tap Mark complete or Next movement when ready." } ?? "Tap Mark complete, then Finish & save.")
            }
            return prefix + " Planned sets logged. " + (nextMovement.map { "Next is \($0.name). Say what’s next to move on, or exercise complete to mark this movement complete." } ?? "Say exercise complete to reach the end of your plan.")
        }
        restUntil = nil
        return prefix + (coachingMode == .voice ? " Say rest for a timer, or what's next to move on." : " Use Rest 60s or Next movement when ready.")
    }
    mutating func advance(markComplete: Bool) -> String {
        guard startedAt != nil else { return "Start the session first." }
        guard let current else { return currentCue }
        if markComplete { completed.insert(current.id) }
        else { skipped.insert(current.id) }
        cursor += 1
        restUntil = nil; activityUntil = nil
        return (markComplete ? "Completed \(current.name). " : "Moving on from \(current.name). ") + currentCue
    }
    mutating func rest(at now: Date = Date(), seconds: Int = 60) -> String {
        guard startedAt != nil, current != nil else { return currentCue }
        guard (15...300).contains(seconds) else { return "Choose a rest between fifteen seconds and five minutes." }
        activityUntil = nil
        restUntil = now.addingTimeInterval(TimeInterval(seconds))
        return "Rest for \(seconds == 60 ? "sixty" : String(seconds)) seconds. Take longer if you need it."
    }
    mutating func startActivity(at now: Date = Date()) -> String {
        guard startedAt != nil, let current, let seconds = targetActivitySeconds else { return "This movement does not have a single timed target. Follow its prescription." }
        if activityUntil != nil { return "The movement timer is already running. Continue at a comfortable pace." }
        restUntil = nil; activityUntil = now.addingTimeInterval(TimeInterval(seconds))
        return "Start \(current.name) now, at a comfortable pace. I’ll let you know when the \(seconds)-second timer ends."
    }
    mutating func clearActivity() { activityUntil = nil }
    mutating func expireActivity(at now: Date = Date()) -> String? {
        guard let deadline = activityUntil, deadline <= now else { return nil }
        activityUntil = nil
        return "Movement timer finished. Take a moment to recover. " + (coachingMode == .voice ? "Say movement complete if you finished it, or what’s next to move on." : "Tap Mark complete if you finished it, or Next movement to move on.")
    }
    mutating func clearRest() { restUntil = nil }
    mutating func expireRest(at now: Date = Date()) -> String? {
        guard let deadline = restUntil, deadline <= now else { return nil }
        restUntil = nil
        return "Rest timer finished. Continue when ready. " + currentCue
    }
    mutating func undoLastSet() {
        guard let current, var sets = repSets[current.id], !sets.isEmpty else { return }
        restUntil = nil
        sets.removeLast(); repSets[current.id] = sets.isEmpty ? nil : sets
        if var weights = weightSets[current.id], !weights.isEmpty { weights.removeLast(); weightSets[current.id] = weights.isEmpty ? nil : weights }
    }
    mutating func select(_ exercise: Exercise) {
        guard startedAt != nil, let index = plan.exercises.firstIndex(where: { $0.id == exercise.id }) else { return }
        cursor = index; skipped.remove(exercise.id); restUntil = nil; activityUntil = nil
    }
    /// Apply a reviewed draft atomically; never erase or relabel recorded work.
    mutating func apply(_ draft: WorkoutAdaptation, at now: Date = Date()) -> Bool {
        guard startedAt != nil, draft.originalIDs == plan.exercises.map(\.id),
              draft.originalCursor == cursor, draft.originalSets == repSets,
              draft.originalWeights == weightSets, draft.originalCompleted == completed,
              draft.originalSkipped == skipped, activityUntil == nil,
              !draft.movements.isEmpty, draft.movements.count <= 50,
              Set(draft.movements.map(\.id)).count == draft.movements.count,
              draft.movements.indices.contains(draft.cursor) else { return false }
        if let expiry = draft.expiresAt, expiry <= now { return false }
        let protected = completed.union(repSets.keys).union(weightSets.keys)
        for id in protected {
            guard let old = plan.exercises.first(where: { $0.id == id }),
                  let new = draft.movements.first(where: { $0.id == id }),
                  old.name == new.name, old.prescription == new.prescription else { return false }
        }
        plan.exercises = draft.movements
        if let title = draft.title { plan.title = title }
        if let minutes = draft.estimatedMinutes { plan.duration = minutes }
        if let kind = draft.activityKind { plan.activityKind = kind }
        cursor = draft.cursor
        skipped.formIntersection(Set(plan.exercises.map(\.id)))
        if let id = draft.skipID { skipped.insert(id) }
        restUntil = nil; activityUntil = nil
        return true
    }

}
