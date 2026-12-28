import Foundation
import Combine

@MainActor final class CustomWorkoutStore: ObservableObject {
    @Published private(set) var workouts: [SavedWorkout] = []
    @Published private(set) var issue: String?
    private let defaults: UserDefaults
    private let key = "repvoice.customWorkouts.v1"
    private var blocked = false
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key) {
            do { workouts = try JSONDecoder().decode([SavedWorkout].self, from: data) }
            catch { blocked = true; issue = "Saved templates could not be read. Existing data has not been overwritten." }
        }
    }
    @discardableResult func save(_ workout: SavedWorkout) -> Bool {
        guard workout.valid, !blocked else { return false }
        var next = workouts
        if let index = next.firstIndex(where: { $0.id == workout.id }) { next[index] = workout }
        else { guard next.count < 100 else { issue = "Limit of 100 saved templates reached."; return false }; next.append(workout) }
        return persist(next)
    }
    func remove(_ id: UUID) { _ = persist(workouts.filter { $0.id != id }) }
    private func persist(_ next: [SavedWorkout]) -> Bool {
        guard !blocked else { return false }
        do { defaults.set(try JSONEncoder().encode(next), forKey: key); workouts = next; issue = nil; return true }
        catch { issue = "Could not save your workout templates."; return false }
    }
}
