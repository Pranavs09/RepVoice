import Foundation

enum FitnessGoal: String, CaseIterable, Codable, Identifiable {
    case strength = "Get stronger", muscle = "Build muscle", weight = "Lose weight / weight management", endurance = "Improve endurance", mobility = "Mobility & flexibility", general = "General fitness", athletic = "Athletic conditioning"
    var id: String { rawValue }
    var activityKind: WorkoutActivityKind {
        switch self { case .strength, .muscle: return .strength; case .endurance: return .cardio; case .mobility: return .mobility; case .weight, .general, .athletic: return .mixed }
    }
    var detail: String {
        switch self {
        case .strength: return "Controlled resistance work with recovery."
        case .muscle: return "Moderate repetitions and consistent resistance training."
        case .weight: return "Sustainable activity and strength; no promised weight loss."
        case .endurance: return "Comfortable aerobic work and gradually longer sessions."
        case .mobility: return "Comfortable range of motion and control."
        case .general: return "A mix of strength, movement and aerobic activity."
        case .athletic: return "Controlled movement, strength and conditioning."
        }
    }
    static func resolve(_ value: String) -> Self {
        if let goal = Self(rawValue: value) { return goal }
        switch value { case "Cardio": return .endurance; case "Mobility": return .mobility; default: return .strength }
    }
}
enum TrainingEquipment: String, CaseIterable, Identifiable, Codable {
    case bodyweight = "No equipment", dumbbells = "Dumbbells", gym = "Gym"
    var id: String { rawValue }
}
enum TrainingLevel: String, CaseIterable, Identifiable, Codable {
    case beginner = "Beginner", intermediate = "Intermediate", experienced = "Experienced"
    var id: String { rawValue }
}
struct CustomWorkoutSettings: Codable, Equatable {
    var goal: FitnessGoal = .strength
    var equipment: TrainingEquipment = .bodyweight
    var level: TrainingLevel = .beginner
    var minutes = 25
    var days = 3
    var valid: Bool { (10...60).contains(minutes) && (1...5).contains(days) }
    var weeklyAdvice: String {
        if goal == .mobility || goal == .endurance { return "Aim for \(days) comfortable sessions weekly; take recovery days as needed." }
        if days > 3 { return "Use this resistance plan on up to three nonconsecutive days; use remaining days for easy aerobic activity or mobility." }
        return "Aim for \(days) nonconsecutive training days per week. Rest between harder sessions."
    }
    func makePlan() -> WorkoutPlan {
        let safeMinutes = min(60, max(10, minutes))
        let sets = level == .beginner ? 2 : 3
        let target = goal == .strength ? (level == .beginner ? 8 : 6) : (goal == .muscle ? 10 : 8)
        func strength(_ name: String, reps: Int? = nil) -> Exercise { Exercise(name: name, prescription: "\(sets) sets · \(reps ?? target) reps") }
        func timed(_ name: String, _ minutes: Int) -> Exercise { Exercise(name: name, prescription: "\(minutes) minutes · comfortable pace") }
        let lower = equipment == .bodyweight ? "Bodyweight squat" : (equipment == .gym ? "Leg press" : "Goblet squat")
        let push = equipment == .bodyweight ? "Incline push-up" : (equipment == .gym ? "Machine chest press" : "Dumbbell bench press")
        let pull = equipment == .bodyweight ? "Prone W raise" : (equipment == .gym ? "Seated cable row" : "One-arm dumbbell row")
        let hinge = equipment == .bodyweight ? "Glute bridge" : (equipment == .gym ? "Machine leg curl" : "Dumbbell Romanian deadlift")
        let aerobic = timed("Brisk walk / easy jog", max(4, safeMinutes / 3))
        var list: [Exercise]
        switch goal {
        case .strength: list = [strength(lower), strength(push), strength(pull), strength(hinge), strength("Dead bug", reps: 8)]
        case .muscle: list = [strength(push), strength(lower), strength(pull), strength(hinge), strength(equipment == .bodyweight ? "Calf raise" : "Dumbbell biceps curl")]
        case .weight: list = [aerobic, strength(lower), strength(push), strength(pull), timed("Easy walk", 4)]
        case .endurance: list = [timed("Easy walk", 3), timed("Brisk walk / easy jog", max(4, safeMinutes - 8)), timed("Easy walk", 3)]
        case .mobility: list = [timed("Cat cow", 2), timed("Thoracic rotation", 3), timed("Hip flexor stretch", 3), timed("Ankle mobility", 3), timed("Gentle stretch", 3)]
        case .general: list = [strength(lower), strength(push), strength(pull), aerobic, strength(hinge)]
        case .athletic: list = [strength(lower), timed("Controlled side steps", 3), strength(push), strength(hinge), aerobic]
        }
        let limit = safeMinutes <= 15 ? 3 : (safeMinutes <= 30 ? 4 : 5)
        if goal == .mobility && safeMinutes <= 15 { list = Array(list.prefix(3)) }
        if goal != .endurance && goal != .mobility {
            list = Array(list.prefix(limit))
            if safeMinutes <= 15 { list = list.map { item in
                guard item.prescription.contains("sets") else { return item }
                return Exercise(name: item.name, prescription: "1" + String(item.prescription.dropFirst()))
            } }
        }
        return WorkoutPlan(title: goal.rawValue, subtitle: "\(equipment.rawValue) · \(level.rawValue) · \(weeklyAdvice)", duration: safeMinutes, icon: "figure.strengthtraining.traditional", exercises: list, activityKind: goal.activityKind)
    }
}

/// Editable local template. New session IDs are generated each time a template is opened.
struct SavedWorkout: Identifiable, Codable {
    var id = UUID()
    var title: String
    var settings: CustomWorkoutSettings
    var exercises: [Exercise]
    var valid: Bool {
        settings.valid && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && title.count <= 80 && (1...20).contains(exercises.count) && exercises.allSatisfy { !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.name.count <= 100 && !$0.prescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.prescription.count <= 120 }
    }
    var plan: WorkoutPlan {
        WorkoutPlan(title: title, subtitle: "\(settings.goal.rawValue) · \(settings.equipment.rawValue) · \(settings.weeklyAdvice)", duration: settings.minutes, icon: "figure.strengthtraining.traditional", exercises: exercises.map { Exercise(name: $0.name, prescription: $0.prescription) }, activityKind: settings.goal.activityKind)
    }
    static func generated(_ settings: CustomWorkoutSettings) -> Self {
        let plan = settings.makePlan()
        return Self(title: plan.title, settings: settings, exercises: plan.exercises)
    }
}
