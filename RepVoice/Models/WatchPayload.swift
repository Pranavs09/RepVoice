import Foundation

struct WatchMovementLog: Codable, Equatable {
    var name: String
    var sets: [Int] = []
    var weightsKg: [Double?] = []
    var valid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && name.count <= 80 && !sets.isEmpty && sets.count <= 200 && sets.allSatisfy { (1...100).contains($0) } && weightsKg.count == sets.count && weightsKg.allSatisfy { value in value.map { $0.isFinite && (0...500).contains($0) } ?? true }
    }
}

/// Minimal transfer payload. New multi-movement records are optional so old
/// Watch sessions still decode and import. No transcripts, raw media or secrets.
struct WatchWorkoutPayload: Codable {
    let id: UUID
    let startedAt: Date
    let endedAt: Date
    let sets: [Int]
    var movement: String? = nil
    var weightsKg: [Double?]? = nil
    var movements: [WatchMovementLog]? = nil
    var valid: Bool {
        guard endedAt > startedAt, endedAt.timeIntervalSince(startedAt) <= 12 * 3600, endedAt <= Date().addingTimeInterval(60), !sets.isEmpty, sets.count <= 200, sets.allSatisfy({ (1...100).contains($0) }) else { return false }
        if let movement, movement.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || movement.count > 80 { return false }
        if let weightsKg, weightsKg.count != sets.count || !weightsKg.allSatisfy({ value in value.map { $0.isFinite && (0...500).contains($0) } ?? true }) { return false }
        if let movements {
            guard !movements.isEmpty, movements.count <= 30, movements.allSatisfy(\.valid), movements.flatMap(\.sets) == sets else { return false }
        }
        return true
    }
}

/// Independent Watch session state; a durable draft preserves real logs if the
/// Watch app is suspended. Rest deadlines are dates, not fragile tick counts.
struct WatchSessionDraft: Codable {
    let id: UUID
    let startedAt: Date
    var selection: String
    var movements: [WatchMovementLog] = []
    var restUntil: Date?
    var sets: [Int] { movements.flatMap(\.sets) }
    var selectedSets: [Int] { movements.first(where: { $0.name == selection })?.sets ?? [] }
    var valid: Bool {
        !selection.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && selection.count <= 80 && movements.count <= 30 && sets.count <= 200 && movements.allSatisfy(\.valid) && Set(movements.map(\.name)).count == movements.count
    }
    mutating func select(_ name: String) {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, name.count <= 80 else { return }
        selection = name; restUntil = nil
    }
    @discardableResult mutating func log(_ reps: Int, kg: Double?, at now: Date = Date()) -> Bool {
        guard valid, now >= startedAt, now.timeIntervalSince(startedAt) < 12 * 3600, sets.count < 200, (1...100).contains(reps), kg.map({ $0.isFinite && (0...500).contains($0) }) ?? true else { return false }
        if let index = movements.firstIndex(where: { $0.name == selection }) {
            movements[index].sets.append(reps); movements[index].weightsKg.append(kg)
        } else {
            guard movements.count < 30 else { return false }
            movements.append(.init(name: selection, sets: [reps], weightsKg: [kg]))
        }
        restUntil = now.addingTimeInterval(60)
        return true
    }
    mutating func undoSelected() {
        guard let index = movements.firstIndex(where: { $0.name == selection }), !movements[index].sets.isEmpty else { return }
        movements[index].sets.removeLast(); movements[index].weightsKg.removeLast()
        if movements[index].sets.isEmpty { movements.remove(at: index) }
        restUntil = nil
    }
    func payload(end: Date = Date()) -> WatchWorkoutPayload? {
        guard valid else { return nil }
        let item = WatchWorkoutPayload(id: id, startedAt: startedAt, endedAt: end, sets: sets, movements: movements)
        return item.valid ? item : nil
    }
}
