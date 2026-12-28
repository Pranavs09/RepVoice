import SwiftUI

struct WorkoutsView: View {
    @ObservedObject var store: CustomWorkoutStore
    let selectedTitle: String
    let hasSelectedPlan: Bool
    let onSelect: (WorkoutPlan) -> Void
    let onReset: () -> Void
    @AppStorage("repvoice.goal") private var goal = "Strength"
    @State private var showCustom = false
    @State private var pendingPlan: WorkoutPlan?

    private var preferredTitle: String {
        switch FitnessGoal.resolve(goal) {
        case .mobility: return "Core & mobility"
        case .endurance: return "Quick cardio"
        default: return "Full body"
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Choose a workout").font(.largeTitle.bold())
                Text("Selected on Home: \(selectedTitle)").font(.subheadline).foregroundStyle(.secondary)
                Button { showCustom = true } label: { Label("Create or edit custom workout", systemImage: "slider.horizontal.3") }
                    .buttonStyle(SessionButtonStyle()).accessibilityIdentifier("workoutsCustom")
                NavigationLink { ExerciseLibraryView() } label: {
                    row(title: "Exercise library", detail: "Browse illustrated technique instructions", icon: "book.fill")
                }.buttonStyle(.plain).accessibilityIdentifier("workoutsLibrary")
                if !store.workouts.isEmpty {
                    Text("Saved workouts").font(.title2.bold())
                    ForEach(store.workouts) { workout in
                        Button { onSelect(workout.plan) } label: {
                            row(title: workout.title, detail: "\(workout.settings.minutes) min · \(workout.exercises.count) moves", icon: "bookmark.fill")
                        }.buttonStyle(.plain)
                    }
                }
                Text("Starter plans").font(.title2.bold())
                Text("Suggested for \(FitnessGoal.resolve(goal).rawValue.lowercased())").font(.caption).foregroundStyle(.secondary)
                if hasSelectedPlan { Button("Reset to my fitness goal", action: onReset).font(.subheadline) }
                ForEach(WorkoutLibrary.plans.sorted { $0.title == preferredTitle && $1.title != preferredTitle }) { plan in
                    Button { onSelect(plan) } label: {
                        row(title: plan.title, detail: "\(plan.subtitle) · \(plan.duration) min · \(plan.exercises.count) moves", icon: plan.icon)
                    }.buttonStyle(.plain)
                }
            }.padding(20)
        }
        .background(AppStyle.background.ignoresSafeArea())
        .navigationTitle("Workouts").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showCustom, onDismiss: {
            if let pendingPlan { self.pendingPlan = nil; onSelect(pendingPlan) }
        }) {
            NavigationStack {
                CustomWorkoutView(store: store) { plan in pendingPlan = plan; showCustom = false }
                    .toolbar { ToolbarItem(placement: .topBarLeading) { RepVoiceBackButton { showCustom = false } } }
            }
        }
    }

    private func row(title: String, detail: String, icon: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.title2).foregroundStyle(AppStyle.lime)
                .frame(width: 48, height: 48).background(AppStyle.lime.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.headline)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary).accessibilityHidden(true)
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(AppStyle.card, in: RoundedRectangle(cornerRadius: 18))
    }
}
