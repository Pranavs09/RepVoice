import Foundation

struct CatalogDocument: Decodable { let exercises: [CatalogExercise] }
struct CatalogExercise: Identifiable, Decodable {
    struct Images: Decodable { let flat: [String: String]? }
    let id: String
    let name_en: String
    let description_en: String
    let category: String
    let difficulty: String
    let primary_muscles: [String]?
    let instructions_en: [String]
    let tips_en: [String]
    let images: Images
    var name: String { name_en }
    var imagePaths: [String] { ["start", "peak", "main"].compactMap { images.flat?[$0] } }
    func matches(_ query: String) -> Bool {
        let haystack = ([name, category, difficulty] + (primary_muscles ?? [])).joined(separator: " ").replacingOccurrences(of: "_", with: " ")
        return query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || haystack.localizedCaseInsensitiveContains(query)
    }
}

/// Explicit aliases only: do not accidentally show a different exercise's technique.
enum ExerciseCatalogMatch {
    static func find(name: String, in items: [CatalogExercise]) -> CatalogExercise? {
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let aliases = ["incline push-up": "incline-push-ups", "bodyweight squat": "bodyweight-squat", "glute bridge": "glute-bridge", "goblet squat": "goblet-squat", "dumbbell bench press": "db-bench-press", "dead bug": "dead-bug", "barbell squat": "squat", "one-arm dumbbell row": "single-arm-db-row", "dumbbell biceps curl": "bicep-curl", "machine leg curl": "leg-curl"]
        if let id = aliases[normalized], let match = items.first(where: { $0.id == id }) { return match }
        return items.first { $0.name.lowercased() == normalized }
    }
}
