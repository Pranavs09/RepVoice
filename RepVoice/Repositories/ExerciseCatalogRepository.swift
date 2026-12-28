import Foundation

@MainActor enum ExerciseCatalogRepository {
    private static var mainCache: [CatalogExercise]?
    static func load(bundle: Bundle = .main) throws -> [CatalogExercise] {
        if bundle == .main, let mainCache { return mainCache }
        guard let url = bundle.url(forResource: "exercises", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        let items = try JSONDecoder().decode(CatalogDocument.self, from: Data(contentsOf: url)).exercises.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        if bundle == .main { mainCache = items }; return items
    }
    static func imageURL(path: String, bundle: Bundle = .main) -> URL? {
        // Permit only known local WebP basenames; no arbitrary paths or URLs.
        let filename = (path as NSString).lastPathComponent
        guard filename.hasSuffix(".webp"), filename.range(of: "^[a-zA-Z0-9_-]+\\.webp$", options: .regularExpression) != nil else { return nil }
        let stem = (filename as NSString).deletingPathExtension
        return bundle.url(forResource: stem, withExtension: "webp", subdirectory: "images/flat") ?? bundle.url(forResource: stem, withExtension: "webp") ?? bundle.url(forResource: stem, withExtension: "webp", subdirectory: "flat")
    }
}
