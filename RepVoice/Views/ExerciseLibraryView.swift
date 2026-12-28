import SwiftUI
import UIKit

struct ExerciseLibraryView: View {
    @StateObject private var model = ExerciseCatalogViewModel()
    var body: some View {
        List {
            Section { Link("Exercise data by RepDB (repdb.co)", destination: URL(string: "https://repdb.co")!) }
            if let error = model.error { Text(error).foregroundStyle(.secondary) }
            if model.filtered.isEmpty && model.error == nil { ContentUnavailableView("No exercises found", systemImage: "magnifyingglass", description: Text("Try a different exercise or muscle.")) }
            ForEach(model.filtered) { item in
                NavigationLink { ExerciseInstructionView(exercise: item) } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(item.name).font(.headline)
                        Text("\(item.category.replacingOccurrences(of: "_", with: " ").capitalized) · \(item.difficulty.capitalized)").font(.caption).foregroundStyle(.secondary)
                    }.padding(.vertical, 5)
                }
            }
        }.navigationTitle("Exercise library").repVoiceBack().searchable(text: $model.search).task { model.load() }
    }
}
struct ExerciseInstructionView: View {
    let exercise: CatalogExercise
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(exercise.name).font(.largeTitle.bold())
                Text(exercise.description_en).foregroundStyle(.secondary)
                ForEach(exercise.imagePaths, id: \.self) { path in
                    if let url = ExerciseCatalogRepository.imageURL(path: path), let image = UIImage(contentsOfFile: url.path) {
                        Image(uiImage: image).resizable().scaledToFit().frame(maxWidth: .infinity).background(.white, in: RoundedRectangle(cornerRadius: 16)).clipShape(RoundedRectangle(cornerRadius: 16)).accessibilityLabel("Exercise illustration: \(path.contains("peak") ? "end position" : "starting position")")
                    } else { Label("Illustration unavailable", systemImage: "photo").foregroundStyle(.secondary) }
                }
                Text("How to perform").font(.title2.bold())
                ForEach(Array(exercise.instructions_en.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: 12) { Text("\(index + 1)").font(.headline).foregroundStyle(AppStyle.lime); Text(step) }
                }
                if !exercise.tips_en.isEmpty {
                    Text("Technique tips").font(.title2.bold())
                    ForEach(Array(exercise.tips_en.enumerated()), id: \.offset) { _, tip in Text("• \(tip)") }
                }
                if let muscles = exercise.primary_muscles, !muscles.isEmpty { Text("Primary muscles: " + muscles.joined(separator: ", ").replacingOccurrences(of: "_", with: " ")).foregroundStyle(.secondary) }
                Text("General information, not medical advice. Use a comfortable range of motion; stop if you feel pain or dizziness.").font(.footnote).foregroundStyle(.secondary)
                Link("Exercise data by RepDB (repdb.co)", destination: URL(string: "https://repdb.co")!)
            }.padding(20)
        }.background(AppStyle.background).navigationTitle("Exercise details").navigationBarTitleDisplayMode(.inline).repVoiceBack()
    }
}
