import Foundation

struct Exercise: Identifiable, Codable {
    var id = UUID()
    var name: String
    var prescription: String
    var loggedSets: [Int]? = nil
    var loggedWeightsKg: [Double?]? = nil
}

enum WorkoutActivityKind: String, Codable { case strength, cardio, mobility, mixed }

struct WorkoutPlan: Identifiable {
    let id = UUID()
    var title: String
    let subtitle: String
    var duration: Int
    let icon: String
    var exercises: [Exercise]
    var activityKind: WorkoutActivityKind? = nil
}

struct WorkoutEntry: Identifiable, Codable {
    var id = UUID()
    let title: String
    let duration: Int
    let date: Date
    let exercises: [Exercise]
    var startedAt: Date? = nil
    var endedAt: Date? = nil
    var healthExported: Bool? = nil
    var activityKind: WorkoutActivityKind? = nil
}
