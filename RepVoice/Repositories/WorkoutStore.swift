import Foundation
import Combine

/// Local repository. Production history uses an atomic, iOS-protected file;
/// custom UserDefaults suites remain available for existing unit tests.
@MainActor final class WorkoutStore: ObservableObject {
    @Published private(set) var entries: [WorkoutEntry] = []
    @Published private(set) var storageIssue: String?
    private let key = "repvoice.workouts.v1"
    private let defaults: UserDefaults
    private let fileURL: URL?
    private var blocked = false
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        fileURL = defaults === UserDefaults.standard ? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent("RepVoice", isDirectory: true).appendingPathComponent("Workouts.json") : nil
        if let fileURL, FileManager.default.fileExists(atPath: fileURL.path) {
            do { entries = try JSONDecoder().decode([WorkoutEntry].self, from: Data(contentsOf: fileURL)) }
            catch { blocked = true; storageIssue = "Workout history could not be read. Unlock your device and restart RepVoice; existing data has not been overwritten." }
        } else if let data = defaults.data(forKey: key) {
            if let saved = try? JSONDecoder().decode([WorkoutEntry].self, from: data) {
                entries = saved
                if fileURL != nil { _ = persist(saved) }
            } else if fileURL != nil { blocked = true; storageIssue = "Old workout history could not be read. The original data has not been overwritten." }
        }
    }
    func log(_ plan: WorkoutPlan, completed: [Exercise], minutes: Int) {
        let entry = WorkoutEntry(title: plan.title, duration: minutes, date: Date(), exercises: completed, activityKind: plan.activityKind)
        _ = persist([entry] + entries)
    }
    @discardableResult func log(_ plan: WorkoutPlan, completed: [Exercise], start: Date, end: Date) -> WorkoutEntry? {
        guard end >= start else { return nil }
        let entry = WorkoutEntry(title: plan.title, duration: max(1, Int(ceil(end.timeIntervalSince(start) / 60))), date: end, exercises: completed, startedAt: start, endedAt: end, activityKind: plan.activityKind)
        return persist([entry] + entries) ? entry : nil
    }
    @discardableResult func importWatch(_ payload: WatchWorkoutPayload) -> WorkoutEntry? {
        guard payload.valid, !entries.contains(where: { $0.id == payload.id }) else { return nil }
        let exercises = payload.movements?.map { Exercise(name: $0.name, prescription: "Watch workout", loggedSets: $0.sets, loggedWeightsKg: $0.weightsKg) } ?? [Exercise(name: payload.movement ?? "Watch workout", prescription: "Self-directed exercise", loggedSets: payload.sets, loggedWeightsKg: payload.weightsKg)]
        let entry = WorkoutEntry(id: payload.id, title: "Watch strength session", duration: max(1, Int(ceil(payload.endedAt.timeIntervalSince(payload.startedAt) / 60))), date: payload.endedAt, exercises: exercises, startedAt: payload.startedAt, endedAt: payload.endedAt, activityKind: .strength)
        return persist([entry] + entries) ? entry : nil
    }
    @discardableResult func markHealthExported(_ id: UUID) -> Bool {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return false }
        var updated = entries; updated[index].healthExported = true; return persist(updated)
    }
    func remove(_ entry: WorkoutEntry) { _ = persist(entries.filter { $0.id != entry.id }) }
    @discardableResult private func persist(_ updated: [WorkoutEntry]) -> Bool {
        guard !blocked else { return false }
        do {
            let data = try JSONEncoder().encode(updated)
            if let fileURL {
                try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
                var url = fileURL; var values = URLResourceValues(); values.isExcludedFromBackup = true; try? url.setResourceValues(values)
                defaults.removeObject(forKey: key)
            } else { defaults.set(data, forKey: key) }
            entries = updated; storageIssue = nil; return true
        } catch { storageIssue = "Could not save workout history. Keep your device unlocked and try again."; return false }
    }
}
