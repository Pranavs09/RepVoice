import Foundation

/// A reviewed, session-bound edit. IDs and recorded prescriptions remain stable.
struct WorkoutAdaptation {
    let originalIDs: [UUID]
    let originalCursor: Int
    let originalSets: [UUID: [Int]]
    let originalWeights: [UUID: [Double?]]
    let originalCompleted: Set<UUID>
    let originalSkipped: Set<UUID>
    let movements: [Exercise]
    let cursor: Int
    let summary: String
    var estimatedMinutes: Int? = nil
    var activityKind: WorkoutActivityKind? = nil
    var title: String? = nil
    var expiresAt: Date? = nil
    var skipID: UUID? = nil
    init(session: WorkoutSession, movements: [Exercise], cursor: Int, summary: String) {
        originalIDs = session.plan.exercises.map(\.id); originalCursor = session.cursor
        originalSets = session.repSets; originalWeights = session.weightSets
        originalCompleted = session.completed; originalSkipped = session.skipped
        self.movements = movements; self.cursor = cursor; self.summary = summary
    }
    var upcoming: [Exercise] { Array(movements.dropFirst(cursor)) }
}

struct ExerciseAlternative: Identifiable, Equatable {
    let name: String
    let equipment: String
    var id: String { name }
}

/// Conservative movement-family alternatives, not arbitrary muscle-name matching.
/// The user must confirm the equipment and the proposed change.
enum ExerciseAlternatives {
    private static let groups: [[ExerciseAlternative]] = [
        [.init(name: "Barbell Bench Press", equipment: "barbell bench"), .init(name: "Dumbbell Floor Press", equipment: "dumbbells"), .init(name: "Machine Chest Press", equipment: "chest press machine"), .init(name: "Push-Up", equipment: "floor space"), .init(name: "Dumbbell Bench Press", equipment: "dumbbell bench")],
        [.init(name: "Barbell Back Squat", equipment: "squat rack"), .init(name: "Goblet Squat", equipment: "dumbbells"), .init(name: "Leg Press", equipment: "leg press machine"), .init(name: "Bodyweight Squat", equipment: "floor space")],
        [.init(name: "Seated Cable Row", equipment: "cable machine"), .init(name: "Single-Arm Dumbbell Row", equipment: "dumbbells"), .init(name: "Bent-Over Dumbbell Row", equipment: "dumbbells")],
        [.init(name: "Dumbbell Shoulder Press", equipment: "dumbbells"), .init(name: "Machine Shoulder Press", equipment: "shoulder press machine")],
        [.init(name: "Lat Pulldown", equipment: "lat pulldown machine"), .init(name: "Pull-Up", equipment: "pull-up bar (if you can do controlled pull-ups)")],
        [.init(name: "Romanian Deadlift", equipment: "barbell"), .init(name: "Dumbbell Romanian Deadlift", equipment: "dumbbells"), .init(name: "Banded Romanian Deadlift", equipment: "resistance band")],
        [.init(name: "Reverse Lunge", equipment: "floor space"), .init(name: "Dumbbell Split Squat", equipment: "dumbbells"), .init(name: "Split Squat", equipment: "floor space")],
        [.init(name: "Machine Bicep Curl", equipment: "bicep curl machine"), .init(name: "Dumbbell Bicep Curl", equipment: "dumbbells")],
        [.init(name: "Machine Calf Raise", equipment: "calf raise machine"), .init(name: "Dumbbell Calf Raise", equipment: "dumbbells"), .init(name: "Bodyweight Calf Raise", equipment: "floor space")],
        [.init(name: "Lying Leg Curl", equipment: "lying leg curl machine"), .init(name: "Seated Leg Curl", equipment: "seated leg curl machine")],
        [.init(name: "Treadmill Running", equipment: "treadmill"), .init(name: "Stationary Bike", equipment: "stationary bike"), .init(name: "Elliptical Trainer", equipment: "elliptical"), .init(name: "Easy walk", equipment: "safe walking space")]
    ]
    static func normalized(_ value: String) -> String {
        value.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: " ")
    }
    static func canonical(_ name: String) -> String {
        let n = normalized(name)
        let aliases = ["bench press":"barbell bench press", "squat":"barbell squat", "barbell back squat":"barbell squat", "treadmill running":"treadmill", "incline treadmill walk":"treadmill", "seated dumbbell shoulder press":"dumbbell shoulder press", "incline push up":"push up", "one arm dumbbell row":"single arm dumbbell row", "cable row":"seated cable row", "machine leg curl":"lying leg curl", "dumbbell biceps curl":"dumbbell bicep curl", "lunges":"reverse lunge", "lunge":"reverse lunge", "calf raise":"bodyweight calf raise", "dumbbell goblet squat":"goblet squat", "brisk walk easy jog":"easy walk", "easy walking":"easy walk", "treadmill walk":"treadmill"]
        return aliases[n] ?? n
    }
    static func alternatives(for exercise: Exercise) -> [ExerciseAlternative] {
        let key = canonical(exercise.name)
        guard let group = groups.first(where: { $0.contains { canonical($0.name) == key } }) else { return [] }
        return group.filter { canonical($0.name) != key }
    }
    static func replacement(_ option: ExerciseAlternative, session: WorkoutSession) -> WorkoutAdaptation? {
        guard session.startedAt != nil, let current = session.current, session.activityUntil == nil,
              !session.completed.contains(current.id), alternatives(for: current).contains(option) else { return nil }
        let logged = session.repSets[current.id, default: []].count
        let prescription: String
        if let seconds = session.targetActivitySeconds { prescription = "\(seconds) seconds · comfortable pace" }
        else {
            // Do not reinterpret an ambiguous prescription or duplicate already logged volume.
            guard let target = session.targetSets, target > logged else { return nil }
            prescription = "\(min(3, target - logged)) sets · 8 reps · comfortable load"
        }
        let new = Exercise(name: option.name, prescription: prescription)
        var movements = session.plan.exercises
        var cursor = session.cursor
        if logged > 0 { cursor += 1; movements.insert(new, at: cursor) }
        else { movements[cursor] = new }
        var draft = WorkoutAdaptation(session: session, movements: movements, cursor: cursor, summary: "Replace \(current.name) with \(option.name), using \(option.equipment). \(prescription).")
        if logged > 0 { draft.skipID = current.id }
        return draft
    }
    static func deferMovement(session: WorkoutSession) -> WorkoutAdaptation? {
        guard session.startedAt != nil, let current = session.current, session.nextMovement != nil, session.activityUntil == nil,
              !session.completed.contains(current.id) else { return nil }
        var movements = session.plan.exercises
        movements.remove(at: session.cursor); movements.append(current)
        return WorkoutAdaptation(session: session, movements: movements, cursor: session.cursor, summary: "Move \(current.name) to the end and do \(movements[session.cursor].name) now. Your logged sets stay with their original exercise.")
    }
}

/// Explicit, reviewed training targets. Never infer a target from a pain report.
enum WorkoutFocus: String, CaseIterable {
    case arms = "Arms", chest = "Chest", back = "Back", shoulders = "Shoulders", legs = "Legs", core = "Core", upper = "Upper body", full = "Full body", cardio = "Cardio", mobility = "Mobility"
    static func parse(_ q: String) -> Self? {
        let aliases: [(Self, [String])] = [(.arms, ["arms", "arm", "biceps and triceps", "biceps", "triceps"]), (.chest, ["chest", "pecs"]), (.back, ["back"]), (.shoulders, ["shoulders", "shoulder"]), (.legs, ["legs", "leg", "lower body"]), (.core, ["core", "abs", "abdominals"]), (.upper, ["upper body"]), (.full, ["full body", "whole body"]), (.cardio, ["cardio", "endurance"]), (.mobility, ["mobility", "flexibility"])]
        let prefixes = ["", "let s do ", "let s have ", "let s have an ", "let s have a ", "let s train ", "let s work on ", "let s work on my ", "i want ", "i want an ", "i want a ", "i want to train ", "i want to work on my ", "train ", "work on ", "my target is ", "today is "]
        let suffixes = ["", " today", " workout", " workout today", " day", " day today"]
        for (focus, names) in aliases {
            if names.contains(where: { name in prefixes.contains(where: { prefix in suffixes.contains(where: { q == prefix + name + $0 }) }) }) { return focus }
        }
        return nil
    }
    func movements(for equipment: TrainingEquipment) -> [String] {
        switch (self, equipment) {
        case (.arms, .dumbbells): return ["Dumbbell Bicep Curl", "Dumbbell Hammer Curl", "Dumbbell Triceps Extension"]
        case (.arms, .gym): return ["Machine Bicep Curl", "Cable Triceps Pushdown", "Dumbbell Hammer Curl"]
        case (.arms, .bodyweight): return ["Close-Grip Incline Push-Up", "Prone W raise"]
        case (.chest, .dumbbells): return ["Dumbbell Floor Press", "Incline Push-Up"]
        case (.chest, .gym): return ["Machine Chest Press", "Dumbbell Floor Press"]
        case (.chest, .bodyweight): return ["Incline Push-Up", "Push-Up"]
        case (.back, .dumbbells): return ["Single-Arm Dumbbell Row", "Bent-Over Dumbbell Row", "Prone W raise"]
        case (.back, .gym): return ["Seated Cable Row", "Lat Pulldown", "Prone W raise"]
        case (.back, .bodyweight): return ["Prone W raise", "Bird Dog"]
        case (.shoulders, .dumbbells): return ["Dumbbell Shoulder Press", "Dumbbell Lateral Raise", "Dumbbell Reverse Fly"]
        case (.shoulders, .gym): return ["Machine Shoulder Press", "Dumbbell Lateral Raise", "Dumbbell Reverse Fly"]
        case (.shoulders, .bodyweight): return ["Wall Slide", "Prone W raise"]
        case (.legs, .dumbbells): return ["Goblet Squat", "Dumbbell Romanian Deadlift", "Dumbbell Calf Raise"]
        case (.legs, .gym): return ["Leg Press", "Seated Leg Curl", "Machine Calf Raise"]
        case (.legs, .bodyweight): return ["Bodyweight Squat", "Glute Bridge", "Bodyweight Calf Raise"]
        case (.core, _): return ["Dead Bug", "Bird Dog", "Glute Bridge"]
        case (.upper, .dumbbells): return ["Dumbbell Shoulder Press", "Dumbbell Floor Press", "Dumbbell Bicep Curl"]
        case (.upper, .gym): return ["Machine Shoulder Press", "Machine Chest Press", "Seated Cable Row"]
        case (.upper, .bodyweight): return ["Incline Push-Up", "Prone W raise", "Push-Up"]
        case (.full, .dumbbells): return ["Goblet Squat", "Dumbbell Floor Press", "Single-Arm Dumbbell Row"]
        case (.full, .gym): return ["Leg Press", "Machine Chest Press", "Seated Cable Row"]
        case (.full, .bodyweight): return ["Bodyweight Squat", "Incline Push-Up", "Glute Bridge"]
        case (.cardio, _), (.mobility, _): return []
        }
    }
}

/// A local dialogue state machine shared by typed and spoken turns. A model can
/// answer other questions, but may not directly write session data.
struct AdaptiveCoach {
    enum Stage { case idle, target, focusTime, equipment, recovery, alternatives }
    private(set) var focus: WorkoutFocus?
    mutating func beginTargetSelection() { if stage == .idle && draft == nil { stage = .target } }
    private(set) var stage: Stage = .idle
    private(set) var draft: WorkoutAdaptation?
    private(set) var equipment: TrainingEquipment?
    private(set) var soreLegs = false
    // A self-reported first session is not proof of fitness or absence of pain.
    private(set) var beginnerSession = false
    var prefersGentleTraining = false
    private var recoveryClarified = false
    private var blockedMovement: UUID?
    mutating func cancelPending() { stage = .idle; draft = nil; blockedMovement = nil; recoveryClarified = false }
    private static func firstSession(_ q: String) -> Bool {
        let patterns = [
            #"^(?:it s |its |it is |today is |today s |this is |this will be )?my first (?:day|workout|session|time)(?: (?:today|here|at the gym|working out|at a gym|training|back))?$"#,
            #"^(?:i m|im|i am) (?:a beginner|new to (?:the gym|working out|exercise|training))$"#,
            #"^(?:i ve|ive|i have) never (?:worked out|trained|exercised) before$"#
        ]
        return patterns.contains { q.range(of: $0, options: .regularExpression) != nil }
    }
    mutating func reject() -> String { cancelPending(); return "No changes made. We’ll keep your current workout." }
    mutating func approve(session: inout WorkoutSession, at now: Date = Date()) -> String {
        guard let draft else { return "There’s no proposed change to approve." }
        cancelPending()
        guard session.apply(draft, at: now) else { return "Your workout changed, the timer is active, or the proposal expired. I haven’t changed your plan. Ask me again when ready." }
        return "Workout updated. " + session.currentCue
    }
    mutating func proposeReplacement(_ option: ExerciseAlternative, session: WorkoutSession) -> String {
        cancelPending()
        guard let edit = ExerciseAlternatives.replacement(option, session: session) else { return "I can’t safely replace this movement right now. Finish or stop its timer first; completed sets won’t be erased." }
        draft = edit; return edit.summary + " Shall we make that change?"
    }
    mutating func proposeDefer(session: WorkoutSession) -> String {
        cancelPending()
        guard let edit = ExerciseAlternatives.deferMovement(session: session) else { return "There isn’t another movement to do first, or the current timer is active. We can look for an alternative instead." }
        draft = edit; return edit.summary + " Shall we do that?"
    }
    mutating func respond(_ text: String, session: inout WorkoutSession, at now: Date = Date()) -> String? {
        let q = ExerciseAlternatives.normalized(text)
        let parsed = stage == .focusTime && Int(q) != nil ? CoachCommand.parse(q + " minutes") : CoachCommand.parse(text)
        if parsed == .safety || parsed == .stop { cancelPending(); return nil }
        let firstSession = Self.firstSession(q)
        if firstSession { beginnerSession = true }
        let approvals = ["yes", "yes please", "sure", "sounds good", "sounds good let s start", "let s start", "okay let s start", "go ahead", "do it", "confirm", "start the workout", "that works", "yes let s do it", "yes let s start", "ok let s start", "sounds good let s go", "yes sounds good", "apply change"]
        if draft != nil {
            if approvals.contains(q) {
                let startTimer = q.contains("start") && draft?.estimatedMinutes != nil
                let answer = approve(session: &session, at: now)
                if startTimer && answer.hasPrefix("Workout updated."), session.targetActivitySeconds != nil {
                    return "Workout updated. " + session.startActivity(at: now)
                }
                return answer
            }
            if ["no", "cancel", "no thanks", "keep my workout", "don t change it"].contains(q) { return reject() }
            if firstSession, draft?.estimatedMinutes != nil, let equipment,
               let minutes = session.remainingBudgetMinutes(at: now),
               let gentleDraft = Self.shortPlan(session: session, equipment: equipment, soreLegs: soreLegs, minutes: minutes, gentle: true, focus: focus) {
                draft = gentleDraft
                return "Welcome! We’ll keep this first session gentle. " + gentleDraft.summary + " Would you like to use this plan?"
            }
            // A new request or normal workout action supersedes the previous proposal.
            cancelPending()
        }
        if let chosen = WorkoutFocus.parse(q), parsed == .question {
            guard session.startedAt != nil, session.current != nil, session.activityUntil == nil else { return "Finish or stop your current movement first." }
            cancelPending(); focus = chosen
            if let minutes = session.remainingBudgetMinutes(at: now) {
                guard minutes >= 6 else { return TrainerGuidance.timeLimited(session, minutes: minutes) }
                stage = equipment == nil ? .equipment : .recovery
                if let equipment { return "\(chosen.rawValue) it is. Still using \(equipment.rawValue.lowercased())? Any soreness, or feeling fresh?" }
                return "\(chosen.rawValue) it is. What equipment do you have available?"
            }
            stage = .focusTime
            return "\(chosen.rawValue) it is. How much time do you have today?"
        }
        if stage == .target || stage == .focusTime {
            if ["current plan", "my current plan", "keep my workout", "keep current workout", "let s start", "start the workout", "sounds good let s start", "usual workout"].contains(q) {
                cancelPending(); focus = nil
                return session.currentCue
            }
        }
        if case .timeBudget(let minutes) = parsed {
            cancelPending(); _ = session.setTimeBudget(minutes, at: now)
            guard minutes >= 6, session.current != nil, session.activityUntil == nil else { return TrainerGuidance.timeLimited(session, minutes: minutes) }
            stage = equipment == nil ? .equipment : .recovery
            if let equipment { return "We have \(minutes) minutes. I remember you have \(equipment.rawValue.lowercased()). " + (focus == nil ? "Are your legs sore or are you feeling fresh?" : "Any soreness, or feeling fresh?") + " Tell me if your equipment has changed." }
            return "We can make \(minutes) minutes count without rushing. What equipment do you have available: dumbbells, a gym, or no equipment?"
        }
        let occupied = ["taken", "occupied", "busy", "not available", "unavailable", "in use", "packed", "can t use", "cannot use"].contains(where: q.contains)
        let substitution = ["alternative", "substitute", "replace this", "swap this", "something else", "don t like this exercise", "don t like doing"].contains(where: q.contains)
        let deferRequest = ["wait", "come back", "do it later", "move it to the end", "next while", "later", "should be free", "will be free", "free in five minutes", "free in 5 minutes"].contains(where: q.contains)
        if (occupied || stage == .alternatives) && ["everything", "packed", "all the machines", "all machines", "rest of", "whole workout"].contains(where: q.contains) && ["only have dumbbells", "only dumbbells", "just dumbbells", "all i have are dumbbells", "all i have is dumbbells"].contains(where: q.contains) && !q.contains("no dumbbells") && !q.contains("dumbbells are taken") {
            cancelPending(); equipment = .dumbbells
            guard let edit = Self.dumbbellsOnly(session: session) else { return "I can’t safely convert the remaining plan while a timer is running or when there’s no suitable uncompleted movement. We can change individual exercises instead." }
            draft = edit; return edit.summary + " Would you like to apply it?"
        }
        if (occupied && deferRequest) || (stage == .alternatives && deferRequest) || ["do this later", "move this exercise to the end", "defer exercise"].contains(q) { return proposeDefer(session: session) }
        if occupied || substitution {
            guard let current = session.current else { return "There’s no current exercise to replace." }
            let options = ExerciseAlternatives.alternatives(for: current)
            cancelPending(); stage = .alternatives; blockedMovement = current.id
            guard !options.isEmpty else { return "I don’t have a reviewed substitute for \(current.name). We can move it to later, skip it, or choose a different workout." }
            return "No problem. For \(current.name), is \(options.map(\.equipment).uniqued().joined(separator: ", ")) available? Or we can move it to later."
        }
        if stage == .alternatives {
            guard session.current?.id == blockedMovement, let current = session.current else { cancelPending(); return "We’ve changed movements. Tell me which equipment is unavailable now." }
            let options = ExerciseAlternatives.alternatives(for: current)
            let negative = ["not free", "not available", "isn t free", "no dumbbells", "no machine", "none", "can t", "cannot", "don t have", "not sure", "aren t free", "out of order", "broken"].contains(where: q.contains)
            if !negative {
                // Require an unambiguous named exercise/equipment response.
                let matches = options.filter { q.contains(ExerciseAlternatives.normalized($0.name)) || q.contains(ExerciseAlternatives.normalized($0.equipment)) }
                if let option = matches.first, matches.count == 1 { return proposeReplacement(option, session: session) }
                if matches.count > 1 { return "Which alternative would you prefer: \(matches.map(\.name).joined(separator: " or "))?" }
            }
            if parsed == .question || parsed == .unknown { return "Which equipment is free? \(options.map(\.equipment).uniqued().joined(separator: ", ")). Or say do this later." }
            cancelPending(); return nil
        }
        if stage == .equipment || stage == .recovery {
            let legs = ["legs", "quads", "hamstrings", "calves", "lower body"].contains(where: q.contains)
            let soreness = q.contains("sore") || q.contains("soreness") || q.contains("fatigue")
            let fresh = ["feeling fresh", "feel fine", "no soreness", "not sore", "nothing sore", "my legs are not sore", "my legs aren t sore", "all good", "i m fresh", "i m feeling fresh", "i am feeling fresh", "fresh", "no", "i feel fine", "i feel fresh", "i m fine", "i am fine", "i feel good", "i m good", "no i m fine", "no i feel fine", "not sore at all", "i m not sore", "i am not sore", "i don t feel sore", "my legs feel fine"].contains(q)
            if fresh { soreLegs = false }
            else if legs && soreness && !q.contains("not sore") && !q.contains("aren t sore") && !q.contains("no soreness") { soreLegs = true }
            let enteredEquipmentStage = stage == .equipment
            if enteredEquipmentStage || q.contains("dumbbell") || q.contains("no equipment") || q.contains("bodyweight") || q.contains("gym equipment") {
                if q.contains("no equipment") || q.contains("bodyweight") { equipment = .bodyweight }
                else if q.contains("dumbbell") && !q.contains("no dumbbell") { equipment = .dumbbells }
                else if (q.contains("gym") || q.contains("machines")) && !q.contains("no machines") && !q.contains("no gym") { equipment = .gym }
                else if enteredEquipmentStage {
                    if firstSession { return "Welcome! We’ll start gently. What equipment do you have today: dumbbells, gym equipment, or none?" }
                    if parsed != .question && parsed != .unknown { cancelPending(); return nil }
                    return "Do you have dumbbells, gym equipment, or no equipment?"
                }
                stage = .recovery
            }
            if soreness && !fresh && !legs { cancelPending(); return "Let’s avoid aggravating soreness. I can’t assess an injury; stop if you have pain. Keep today easy or rest, and choose a comfortable movement when ready." }
            // A first-day answer gives useful experience context. Proceed with a
            // conservative proposal, without claiming that the user feels fresh.
            let gentleChoice = ["gentle", "gentle session", "easy session", "keep it easy", "take it easy", "a gentle session", "something easy"].contains(q)
            let usualChoice = ["usual workout", "my usual workout", "ready for my usual workout"].contains(q)
            if stage == .recovery && !firstSession && !fresh && !soreness && !gentleChoice && !usualChoice && !(enteredEquipmentStage && beginnerSession) {
                if parsed != .question && parsed != .unknown { cancelPending(); return nil }
                if enteredEquipmentStage { return focus == nil ? "Great. Are your legs sore from training, or are you feeling fresh today?" : "Great. Any soreness, or feeling fresh today?" }
                if !recoveryClarified {
                    recoveryClarified = true
                    return "I may have misunderstood. Would you prefer a gentle session today, or do you feel ready for your usual workout?"
                }
                cancelPending()
                return "Let’s leave the plan unchanged for now. You can continue with the current workout when comfortable, or ask for a shorter one anytime."
            }
            // A gentle answer to the alternate clarification also produces a low-volume plan.
            let gentle = beginnerSession || gentleChoice || prefersGentleTraining
            guard let equipment, let minutes = session.remainingBudgetMinutes(at: now), minutes >= 6 else { cancelPending(); return "We’re short on time. Cool down comfortably and save your work." }
            guard let edit = Self.shortPlan(session: session, equipment: equipment, soreLegs: soreLegs, minutes: minutes, gentle: gentle, focus: focus) else { cancelPending(); return "I’ll preserve your current plan and recorded work. We can replace individual exercises or finish early without rushing." }
            stage = .idle; recoveryClarified = false; draft = edit
            let intro = beginnerSession ? "Welcome to your first session! We’ll start gently and learn the movements. " : ""
            return intro + edit.summary + " Ready to start this revised workout?"
        }
        if firstSession { return "Welcome! We’ll take it one step at a time. Tell me how many minutes you have today and I can suggest a gentle starter workout. Stop if anything hurts." }
        return nil
    }
    /// Convert only movements with known, reviewed equivalents. Unmatched, unlogged
    /// movements are explicitly omitted in the preview, never silently invented.
    static func dumbbellsOnly(session: WorkoutSession) -> WorkoutAdaptation? {
        guard session.startedAt != nil, session.current != nil, session.activityUntil == nil else { return nil }
        let existing = session.plan.exercises
        let protected = session.completed.union(session.repSets.keys).union(session.weightSets.keys)
        let compatible: Set<String> = ["goblet squat", "dumbbell floor press", "single arm dumbbell row", "bent over dumbbell row", "dumbbell shoulder press", "dumbbell bicep curl", "dumbbell biceps curl", "dumbbell romanian deadlift", "bodyweight squat", "push up", "glute bridge", "dead bug", "bird dog", "gentle stretch", "easy walk", "gentle warm up", "gentle shoulder warm up"]
        var prior = Array(existing.prefix(session.cursor))
        var next: [Exercise] = []
        var omitted: [String] = []
        for item in existing.dropFirst(session.cursor) {
            // Never drop recorded movements or change their prescriptions.
            if protected.contains(item.id) { prior.append(item); continue }
            let canonical = ExerciseAlternatives.canonical(item.name)
            if compatible.contains(canonical) { next.append(item); continue }
            if let option = ExerciseAlternatives.alternatives(for: item).first(where: { $0.equipment == "dumbbells" }),
               item.prescription.lowercased().contains("sets") && item.prescription.lowercased().contains("rep") {
                let count = Int(item.prescription.prefix(while: \.isNumber)) ?? 1
                next.append(Exercise(name: option.name, prescription: "\(max(1, min(2, count))) sets · 8 reps · comfortable load"))
            } else { omitted.append(item.name) }
        }
        guard !next.isEmpty else { return nil }
        let detail = omitted.isEmpty ? "" : " Omit unsupported movements: \(omitted.joined(separator: ", "))."
        return WorkoutAdaptation(session: session, movements: prior + next, cursor: prior.count, summary: "Use dumbbells or bodyweight for the rest: \(next.map(\.name).joined(separator: ", ")). Your recorded work stays unchanged." + detail)
    }
    static func shortPlan(session: WorkoutSession, equipment: TrainingEquipment, soreLegs: Bool, minutes: Int, gentle: Bool = false, focus: WorkoutFocus? = nil) -> WorkoutAdaptation? {
        guard session.startedAt != nil, session.current != nil, session.activityUntil == nil, minutes >= 6 else { return nil }
        let existing = session.plan.exercises
        let protected = session.completed.union(session.repSets.keys).union(session.weightSets.keys)
        let preserved = Array(existing.prefix(session.cursor)) + (session.current.map { protected.contains($0.id) ? [$0] : [] } ?? [])
        guard protected.isSubset(of: Set(preserved.map(\.id))) else { return nil }
        let originalKind = session.plan.activityKind ?? (session.plan.title.lowercased().contains("cardio") ? .cardio : (session.plan.title.lowercased().contains("mobility") ? .mobility : .strength))
        let upper = soreLegs
        var names: [String]
        var kind = originalKind
        if originalKind == .cardio && !upper {
            names = []; kind = .cardio
        } else if originalKind == .mobility && !upper {
            names = []; kind = .mobility
        } else if upper {
            kind = .strength
            switch equipment {
            case .dumbbells: names = ["Dumbbell Shoulder Press", "Dumbbell Floor Press", "Dumbbell Bicep Curl"]
            case .gym: names = ["Machine Shoulder Press", "Machine Chest Press", "Seated Cable Row"]
            case .bodyweight: names = ["Incline Push-Up", "Prone W raise", "Push-Up"]
            }
        } else {
            switch equipment {
            case .dumbbells: names = ["Goblet Squat", "Dumbbell Floor Press", "Single-Arm Dumbbell Row"]
            case .gym: names = ["Leg Press", "Machine Chest Press", "Seated Cable Row"]
            case .bodyweight: names = ["Bodyweight Squat", "Incline Push-Up", "Glute Bridge"]
            }
        }
        var actualFocus = focus
        if soreLegs, let focus, [.legs, .full, .cardio, .core, .mobility].contains(focus) { actualFocus = .upper }
        if let actualFocus {
            kind = actualFocus == .cardio ? .cardio : (actualFocus == .mobility ? .mobility : .strength)
            names = actualFocus.movements(for: equipment)
        }
        var upcoming: [Exercise]
        if kind == .cardio { upcoming = [.init(name: "Easy walk", prescription: "2 minutes"), .init(name: gentle ? "Easy walk" : "Brisk walk / easy jog", prescription: "\(max(1, gentle ? min(8, minutes - 5) : minutes - 5)) minutes · comfortable pace"), .init(name: "Easy walk", prescription: "2 minutes")] }
        else if kind == .mobility { upcoming = [.init(name: "Cat cow", prescription: "2 minutes"), .init(name: "Thoracic rotation", prescription: "2 minutes"), .init(name: "Gentle stretch", prescription: "2 minutes")] }
        else {
            let count = min(3, max(1, (minutes - 5) / 4))
            let sets = gentle || minutes < 10 ? 1 : 2
            let selected = Array(names.prefix(count))
            upcoming = [.init(name: upper ? "Gentle shoulder warm-up" : "Gentle warm-up", prescription: "3 minutes · comfortable movement")]
            upcoming += selected.map { .init(name: $0, prescription: "\(sets) sets · 8 reps · comfortable load") }
            upcoming.append(.init(name: "Gentle stretch", prescription: "2 minutes · comfortable range"))
        }
        let guidance = (gentle ? "Start with easy effort and stop if anything hurts. No need to fill the whole time. " : "") + (upper ? "Give your legs a break and focus on comfortable upper-body work. " : "Keep the session focused and leave time for recovery. ")
        var edit = WorkoutAdaptation(session: session, movements: preserved + upcoming, cursor: preserved.count, summary: "Here’s a revised \(minutes)-minute target using \(equipment.rawValue.lowercased()). \(guidance)\(upcoming.map(\.name).joined(separator: ", ")). I’ll keep all recorded work. Timing is approximate; don’t rush or train through pain.")
        if let actualFocus {
            let note = actualFocus == .arms && equipment == .bodyweight ? " Without resistance equipment, direct biceps training is limited." : ""
            let recoveryNote = actualFocus != focus ? " Let’s give your legs a break." : ""
            edit = WorkoutAdaptation(session: session, movements: preserved + upcoming, cursor: preserved.count, summary: "Here’s a \(minutes)-minute \(actualFocus.rawValue.lowercased()) workout using \(equipment.rawValue.lowercased())." + recoveryNote + note + " \(upcoming.map(\.name).joined(separator: ", ")). Keep it comfortable; timing is approximate. Your recorded work stays unchanged.")
            edit.title = protected.isEmpty ? "\(actualFocus.rawValue) workout" : "\(session.plan.title) · \(actualFocus.rawValue) focus"
        }
        edit.estimatedMinutes = minutes; edit.activityKind = protected.isEmpty ? kind : .mixed; edit.expiresAt = session.timeBudgetUntil
        return edit
    }
}

private extension Array where Element: Hashable {
    func uniqued() -> [Element] { var seen = Set<Element>(); return filter { seen.insert($0).inserted } }
}
