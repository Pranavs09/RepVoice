import Foundation
import Combine

@MainActor final class ExerciseCatalogViewModel: ObservableObject {
    @Published private(set) var exercises: [CatalogExercise] = []
    @Published private(set) var error: String?
    @Published var search = ""
    var filtered: [CatalogExercise] { exercises.filter { $0.matches(search) } }
    func load() {
        guard exercises.isEmpty else { return }
        do { exercises = try ExerciseCatalogRepository.load(); error = nil }
        catch { self.error = "Exercise library could not load. Check the app resources." }
    }
}
