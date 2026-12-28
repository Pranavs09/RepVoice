import SwiftUI

struct CustomWorkoutView: View {
    @ObservedObject var store: CustomWorkoutStore
    let onUse: (WorkoutPlan) -> Void
    @AppStorage("repvoice.goal") private var storedGoal = "Strength"
    @State private var draft = SavedWorkout.generated(CustomWorkoutSettings())
    @State private var error = false
    @State private var saveMessage = ""
    @State private var catalog: [CatalogExercise] = []
    @State private var catalogSearch = ""
    @State private var showCatalog = false
    @State private var deleteCandidate: SavedWorkout?
    @State private var initialized = false
    var body: some View {
        Form {
            Section("Build your workout") {
                Picker("Goal", selection: $draft.settings.goal) { ForEach(FitnessGoal.allCases) { Text($0.rawValue).tag($0) } }
                Text(draft.settings.goal.detail).font(.caption).foregroundStyle(.secondary)
                Picker("Equipment", selection: $draft.settings.equipment) { ForEach(TrainingEquipment.allCases) { Text($0.rawValue).tag($0) } }
                Picker("Experience", selection: $draft.settings.level) { ForEach(TrainingLevel.allCases) { Text($0.rawValue).tag($0) } }
                Stepper("Session: \(draft.settings.minutes) min", value: $draft.settings.minutes, in: 10...60, step: 5)
                Stepper("Days per week: \(draft.settings.days)", value: $draft.settings.days, in: 1...5)
                Text(draft.settings.weeklyAdvice).font(.caption).foregroundStyle(.secondary)
                Button("Generate / replace exercise list") {
                    let settings = draft.settings; let id = draft.id; var generated = SavedWorkout.generated(settings); generated.id = id; draft = generated; saveMessage = "Generated new exercise list. Review before saving."
                }
                Text("Select your preferences, then generate to apply them to the exercise list. Generation uses local, editable templates. Duration is an estimate; no automatic load increases or weight-loss promises.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Edit your template") {
                TextField("Workout name", text: $draft.title)
                ForEach($draft.exercises) { $exercise in
                    VStack(alignment: .leading) {
                        TextField("Exercise name", text: $exercise.name)
                        TextField("e.g. 3 sets · 8 reps", text: $exercise.prescription).font(.subheadline)
                    }
                }.onDelete { draft.exercises.remove(atOffsets: $0) }.onMove { draft.exercises.move(fromOffsets: $0, toOffset: $1) }
                Button("Add exercise manually") { draft.exercises.append(Exercise(name: "", prescription: "2 sets · 8 reps")) }.disabled(draft.exercises.count >= 20)
                Button("Add from exercise library") { showCatalog = true }.disabled(draft.exercises.count >= 20)
                Button("Save template") { if store.save(draft) { saveMessage = "Template saved on this device." } else { error = true } }.disabled(!draft.valid)
                Button("Use with coach on Home") { if draft.valid { onUse(draft.plan) } }.disabled(!draft.valid)
                if !saveMessage.isEmpty { Text(saveMessage).font(.caption).foregroundStyle(.secondary) }
                if let issue = store.issue { Text(issue).foregroundStyle(.orange) }
            }
            Section("Saved workouts") {
                if store.workouts.isEmpty { Text("Your saved templates will appear here.").foregroundStyle(.secondary) }
                ForEach(store.workouts) { item in
                    VStack(alignment: .leading) {
                        Text(item.title).font(.headline)
                        Text("\(item.settings.goal.rawValue) · \(item.exercises.count) movements").font(.caption).foregroundStyle(.secondary)
                        HStack {
                            Button("Use") { onUse(item.plan) }
                            Spacer(); Button("Edit") { draft = item; saveMessage = "Editing saved template." }
                            Spacer(); Button("Delete", role: .destructive) { deleteCandidate = item }
                        }.buttonStyle(.borderless)
                    }
                }
            }
        }.navigationTitle("Custom workouts")
            .toolbar { EditButton() }
            .task { if !initialized { var settings = CustomWorkoutSettings(); settings.goal = FitnessGoal.resolve(storedGoal); draft = .generated(settings); initialized = true }; catalog = (try? ExerciseCatalogRepository.load()) ?? [] }
            .sheet(isPresented: $showCatalog) {
                NavigationStack {
                    List(catalog.filter { $0.matches(catalogSearch) }) { item in
                        Button(item.name) { if draft.exercises.count < 20 { draft.exercises.append(Exercise(name: item.name, prescription: "2 sets · 8 reps")) }; showCatalog = false }
                    }.searchable(text: $catalogSearch).navigationTitle("Add exercise").toolbar { ToolbarItem(placement: .topBarLeading) { RepVoiceBackButton { showCatalog = false } } }
                }
            }
            .alert("Template not saved", isPresented: $error) { Button("OK", role: .cancel) {} } message: { Text(store.issue ?? "Check the workout name and movement list.") }
            .confirmationDialog("Delete saved workout?", isPresented: Binding(get: { deleteCandidate != nil }, set: { if !$0 { deleteCandidate = nil } }), presenting: deleteCandidate) { item in
                Button("Delete", role: .destructive) { store.remove(item.id); deleteCandidate = nil }
            } message: { _ in Text("Completed workout history is not affected.") }
    }
}
