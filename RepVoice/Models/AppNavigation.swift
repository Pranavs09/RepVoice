import Foundation

/// Root destinations are independent of the nested navigation stacks.
enum RepVoiceTab: String, CaseIterable {
    case home, workouts, form, progress, examPrep

    var title: String {
        switch self {
        case .home: return "Home"
        case .workouts: return "Workouts"
        case .form: return "Form"
        case .progress: return "Progress"
        case .examPrep: return "Exam Prep"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house"
        case .workouts: return "dumbbell"
        case .form: return "camera"
        case .progress: return "chart.bar.xaxis"
        case .examPrep: return "graduationcap"
        }
    }
}

struct RepVoiceNavigation {
    private(set) var selected: RepVoiceTab = .home

    /// Keep the active Home workout mounted until the user saves or discards it.
    /// Nested exercise details are still accessible through Home's stack.
    @discardableResult mutating func select(_ destination: RepVoiceTab, homeWorkoutActive: Bool) -> Bool {
        guard !homeWorkoutActive || destination == selected else { return false }
        selected = destination
        return true
    }
}

struct WeeklyWorkoutProgress {
    let completed: Int
    let target: Int

    init(entries: [WorkoutEntry], target: Int, date: Date = Date(), calendar: Calendar = .current) {
        self.target = min(7, max(1, target))
        if let week = calendar.dateInterval(of: .weekOfYear, for: date) {
            completed = entries.filter { $0.date >= week.start && $0.date < week.end && $0.date <= date }.count
        } else {
            completed = 0
        }
    }

    var fraction: Double { Double(min(completed, target)) / Double(target) }
    var remaining: Int { max(0, target - completed) }
    var reached: Bool { completed >= target }
}
