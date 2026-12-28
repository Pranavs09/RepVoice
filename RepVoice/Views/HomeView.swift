import SwiftUI

struct HomeView: View {
    let plan: WorkoutPlan
    let entries: [WorkoutEntry]
    let storageIssue: String?
    @Binding var sessionOpen: Bool
    let onChooseWorkout: () -> Void
    let onSettings: () -> Void
    let onSave: (WorkoutPlan, [Exercise], Date, Date) -> Bool
    @AppStorage("repvoice.preferredName") private var preferredName = ""
    @AppStorage("repvoice.weeklyGoal") private var weeklyGoal = 3

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if !sessionOpen {
                        VStack(alignment: .leading, spacing: 6) {
                            let name = TrainerGuidance.preferredName(preferredName)
                            Text(name.isEmpty ? "Ready to train?" : "Hello, \(name).").font(.largeTitle.bold())
                            Text("Make today's session count.").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    if sessionOpen {
                        Text("Finish & save or discard to return to the other tabs.").font(.caption).foregroundStyle(.secondary)
                    }
                    if let storageIssue { Text(storageIssue).font(.caption).foregroundStyle(.orange) }
                    HomeCoachCard(plan: plan, sessionOpen: $sessionOpen, onSave: onSave,
                                  selectionHint: "Start once and talk between spoken cues. Change your selected workout in Workouts.", history: entries)
                        .id("homeCoach")
                    if !sessionOpen {
                        HStack(alignment: .center) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Today's training").font(.headline)
                                Text("\(plan.title) · \(plan.duration) min estimated").font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 12)
                            Button("Change", action: onChooseWorkout).font(.subheadline.weight(.medium))
                                .accessibilityIdentifier("homeChangeWorkout")
                        }.padding(16).background(AppStyle.card, in: RoundedRectangle(cornerRadius: 18))
                        WeeklyGoalCard(entries: entries, target: weeklyGoal)
                        let recent = TrainingInsights.exposure(entries: entries).filter { Date().timeIntervalSince($0.lastTrained) < 48 * 3600 }.prefix(3)
                        if !recent.isEmpty {
                            VStack(alignment: .leading, spacing: 5) {
                                Label("Recent training", systemImage: "heart.text.square").font(.headline)
                                Text(recent.map(\.muscle).joined(separator: ", ") + " trained in the last 48 hours.").font(.subheadline)
                                Text("Consider a different focus or an easier session if you’re still tired or sore.").font(.caption).foregroundStyle(.secondary)
                            }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(AppStyle.card, in: RoundedRectangle(cornerRadius: 18))
                        }
                    }
                }.padding(20).padding(.bottom, 12)
            }
            .background(AppStyle.background.ignoresSafeArea())
            .navigationTitle("RepVoice").navigationBarTitleDisplayMode(.inline)
            .toolbar(sessionOpen ? .hidden : .visible, for: .tabBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if !sessionOpen {
                        Button(action: onSettings) { Image(systemName: "gearshape").font(.headline) }
                            .accessibilityLabel("Settings").accessibilityIdentifier("homeSettings")
                    }
                }
            }
            .onChange(of: plan.id) { _, _ in
                if !sessionOpen { withAnimation { scroll.scrollTo("homeCoach", anchor: .top) } }
            }
        }
    }
}

struct WeeklyGoalCard: View {
    let entries: [WorkoutEntry]
    let target: Int
    var body: some View {
        let progress = WeeklyWorkoutProgress(entries: entries, target: target)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Weekly goal").font(.headline)
                Spacer()
                Text("\(progress.completed) / \(progress.target)").font(.headline.monospacedDigit()).foregroundStyle(AppStyle.lime)
            }
            ProgressView(value: progress.fraction).tint(AppStyle.lime)
                .accessibilityLabel("Weekly workout goal")
                .accessibilityValue("\(progress.completed) of \(progress.target) saved workouts")
            Text(progress.reached ? "Goal reached! Enjoy your recovery time." : "\(progress.remaining) more \(progress.remaining == 1 ? "session" : "sessions") to reach your goal.")
                .font(.caption).foregroundStyle(.secondary)
        }.padding(16).background(AppStyle.card, in: RoundedRectangle(cornerRadius: 18))
    }
}
