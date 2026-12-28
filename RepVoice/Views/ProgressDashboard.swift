import SwiftUI
import Charts

struct ProgressDashboard: View {
    let entries: [WorkoutEntry]
    let storageIssue: String?
    let healthStatus: String
    let exporting: Bool
    let onExport: (WorkoutEntry) -> Void
    let onDelete: (WorkoutEntry) -> Void
    @AppStorage("repvoice.weeklyGoal") private var weeklyGoal = 3
    @State private var catalog: [CatalogExercise] = []
    @State private var deleteCandidate: WorkoutEntry?
    @State private var showDeleteConfirmation = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Your activity").font(.largeTitle.bold())
                WeeklyGoalCard(entries: entries, target: weeklyGoal)
                let exposure = TrainingInsights.exposure(entries: entries, catalog: catalog)
                if !exposure.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Recent muscle training").font(.headline)
                        Text("Last 7 days of logged sets. This is not a measurement of recovery; listen to how you feel.").font(.caption).foregroundStyle(.secondary)
                        ForEach(exposure) { item in
                            HStack { Text(item.muscle); Spacer(); Text(item.status(at: Date())).font(.caption).foregroundStyle(.secondary) }
                        }
                    }.padding(16).background(AppStyle.card, in: RoundedRectangle(cornerRadius: 16))
                }
                if let storageIssue { Text(storageIssue).font(.caption).foregroundStyle(.orange) }
                if !healthStatus.isEmpty { Text(healthStatus).font(.caption).foregroundStyle(.secondary) }
                if entries.isEmpty {
                    ContentUnavailableView("No workouts yet", systemImage: "chart.bar", description: Text("Finish and save a workout to see your progress."))
                } else {
                    Text("\(entries.count) sessions · \(entries.reduce(0) { $0 + $1.duration }) minutes").font(.headline).foregroundStyle(AppStyle.lime)
                    Chart(entries.sorted { $0.date < $1.date }) { entry in
                        BarMark(x: .value("Date", entry.date, unit: .day), y: .value("Minutes", entry.duration)).foregroundStyle(AppStyle.lime)
                    }.frame(height: 200).accessibilityLabel("Workout minutes by date")
                    Text("Recorded repetitions").font(.title2.bold())
                    let grouped = Dictionary(grouping: entries.flatMap(\.exercises), by: \.name)
                    ForEach(grouped.keys.sorted(), id: \.self) { name in
                        let sets = grouped[name, default: []].flatMap { $0.loggedSets ?? [] }
                        if !sets.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack { Text(name); Spacer(); Text("\(sets.count) sets · \(sets.max() ?? 0) best reps").foregroundStyle(.secondary) }
                                if let best = grouped[name, default: []].flatMap({ $0.loggedWeightsKg ?? [] }).compactMap({ $0 }).max() {
                                    Text("Heaviest recorded: \(best, format: .number.precision(.fractionLength(0...1))) kg").font(.caption).foregroundStyle(AppStyle.lime)
                                }
                            }
                        }
                    }
                    Text("Workout history").font(.title2.bold())
                    ForEach(entries) { entry in historyRow(entry) }
                }
            }.padding(20)
        }
        .background(AppStyle.background.ignoresSafeArea())
        .task { catalog = (try? ExerciseCatalogRepository.load()) ?? [] }
        .navigationTitle("Progress").navigationBarTitleDisplayMode(.inline)
        .alert("Delete session?", isPresented: $showDeleteConfirmation, presenting: deleteCandidate) { entry in
            Button("Delete", role: .destructive) { onDelete(entry); deleteCandidate = nil }
            Button("Cancel", role: .cancel) { deleteCandidate = nil }
        } message: { entry in
            Text("Delete \(entry.title) from your RepVoice history? Any Apple Health export is not deleted.")
        }
    }

    private func historyRow(_ entry: WorkoutEntry) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(AppStyle.lime).font(.title3).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.title).font(.headline)
                    Text(entry.date, style: .date).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                Text("\(entry.duration) min").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            ForEach(entry.exercises) { exercise in
                if let sets = exercise.loggedSets, !sets.isEmpty {
                    Text(exercise.name + ": " + sets.map(String.init).joined(separator: ", ") + " reps")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack {
                if entry.healthExported == true {
                    Label("Exported to Apple Health", systemImage: "heart.fill").foregroundStyle(.pink).font(.caption)
                } else if entry.startedAt != nil {
                    Button { onExport(entry) } label: { Label("Export to Health", systemImage: "heart") }
                        .font(.subheadline).disabled(exporting)
                }
                Spacer(minLength: 8)
                Button(role: .destructive) {
                    deleteCandidate = entry; showDeleteConfirmation = true
                } label: { Image(systemName: "trash").padding(8) }
                    .accessibilityLabel("Delete \(entry.title) session")
            }
        }.padding(16).background(AppStyle.card, in: RoundedRectangle(cornerRadius: 18))
    }
}
