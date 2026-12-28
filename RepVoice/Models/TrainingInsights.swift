import Foundation

/// Historical workout exposure, not a measurement of recovery or a diagnosis.
struct MuscleExposure: Identifiable, Equatable {
    let muscle: String
    let lastTrained: Date
    let sets: Int
    var id: String { muscle }
    func status(at now: Date) -> String {
        let hours = now.timeIntervalSince(lastTrained) / 3600
        return hours < 24 ? "Trained recently" : (hours < 48 ? "Trained within 48h" : "Last logged over 48h ago")
    }
}

enum TrainingInsights {
    static func muscles(for name: String, catalog: [CatalogExercise] = []) -> [String] {
        if let item = ExerciseCatalogMatch.find(name: name, in: catalog), let groups = item.primary_muscles, !groups.isEmpty {
            return Array(Set(groups.map { $0.replacingOccurrences(of: "_", with: " ").capitalized })).sorted()
        }
        let key = ExerciseAlternatives.normalized(name)
        if key.contains("triceps") { return ["Triceps"] }
        if key.contains("bicep") || key.contains("hammer curl") { return ["Biceps"] }
        if key.contains("squat") || key.contains("leg press") || key.contains("lunge") { return ["Glutes", "Quadriceps"] }
        if key.contains("deadlift") || key.contains("leg curl") || key.contains("glute bridge") { return ["Glutes", "Hamstrings"] }
        if key.contains("calf") { return ["Calves"] }
        if key.contains("chest press") || key.contains("bench press") || key.contains("floor press") || key.contains("push up") { return ["Chest", "Triceps"] }
        if key.contains("shoulder press") || key.contains("lateral raise") { return ["Shoulders"] }
        if key.contains("row") || key.contains("pulldown") || key.contains("pull up") { return ["Back", "Biceps"] }
        if key.contains("plank") || key.contains("dead bug") || key.contains("bird dog") { return ["Core"] }
        return []
    }
    static func exposure(entries: [WorkoutEntry], catalog: [CatalogExercise] = [], now: Date = Date()) -> [MuscleExposure] {
        var result: [String: MuscleExposure] = [:]
        for entry in entries where entry.date <= now && now.timeIntervalSince(entry.date) <= 7 * 86400 {
            for exercise in entry.exercises {
                let sets = (exercise.loggedSets ?? []).filter { $0 > 0 }.count
                guard sets > 0 else { continue }
                for muscle in muscles(for: exercise.name, catalog: catalog) {
                    let previous = result[muscle]
                    result[muscle] = MuscleExposure(muscle: muscle, lastTrained: max(previous?.lastTrained ?? entry.date, entry.date), sets: (previous?.sets ?? 0) + sets)
                }
            }
        }
        return result.values.sorted { $0.lastTrained == $1.lastTrained ? $0.muscle < $1.muscle : $0.lastTrained > $1.lastTrained }
    }
    static func lastWeightedSets(for name: String, entries: [WorkoutEntry], now: Date = Date()) -> [(reps: Int, kg: Double)] {
        let key = ExerciseAlternatives.canonical(name)
        for entry in entries.filter({ $0.date <= now }).sorted(by: { $0.date > $1.date }) {
            let result = entry.exercises.filter { ExerciseAlternatives.canonical($0.name) == key }.flatMap { item in
                zip(item.loggedSets ?? [], item.loggedWeightsKg ?? []).compactMap { reps, kg -> (reps: Int, kg: Double)? in
                    guard let kg, kg.isFinite, (0...500).contains(kg), (1...100).contains(reps) else { return nil }
                    return (reps, kg)
                }
            }
            if !result.isEmpty { return result }
        }
        return []
    }
    static func progression(for name: String, entries: [WorkoutEntry], now: Date = Date()) -> String? {
        guard let set = lastWeightedSets(for: name, entries: entries, now: now).last else { return nil }
        let kg = String(format: "%.1f", set.kg)
        return "Last recorded: \(set.reps) reps at \(kg) kg. Start at a comfortable load. Only consider a small increase if all prescribed sets were controlled, you recovered, and today's effort feels easy."
    }
    static func summary(title: String, exercises: [Exercise]) -> String {
        let sets = exercises.flatMap { $0.loggedSets ?? [] }.filter { $0 > 0 }
        let count = exercises.count
        return "Workout saved: \(title). \(count) recorded movement\(count == 1 ? "" : "s"), \(sets.count) logged set\(sets.count == 1 ? "" : "s") and \(sets.reduce(0,+)) logged reps. Nice work. Cool down and give yourself time to recover."
    }
    static func context(entries: [WorkoutEntry], current: String?, now: Date = Date()) -> String {
        let groups = exposure(entries: entries, now: now).prefix(4).map { "\($0.muscle): \($0.status(at: now))" }.joined(separator: "; ")
        let history = current.flatMap { progression(for: $0, entries: entries, now: now) } ?? "No matching weighted history."
        return "Recent logged muscle exposure: \(groups.isEmpty ? "none known" : groups). \(history) Exposure does not prove recovery."
    }
}
