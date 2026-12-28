import SwiftUI

struct PolicePreparationView: View {
    @AppStorage("repvoice.police.agency") private var agency = "New Westminster Police"
    @AppStorage("repvoice.police.level") private var level = "Beginner"
    @AppStorage("repvoice.police.date") private var testTimestamp = Date().addingTimeInterval(60 * 60 * 24 * 56).timeIntervalSince1970
    @AppStorage("repvoice.police.best") private var legacyBest = 0
    @AppStorage("repvoice.police.practice.v1") private var practiceData = Data()
    @State private var attemptStart: Date?
    @State private var lastSeconds = 0
    @State private var openedWorkout: WorkoutPlan?
    let onSelect: (WorkoutPlan) -> Void
    let onSave: (WorkoutPlan, [Exercise], Date, Date) -> Bool
    var history: [WorkoutEntry] = []
    private var selected: PoliceAgency { PoliceAgency.resolve(agency) }
    private var selection: Binding<String> { Binding(get: { selected.id }, set: { agency = $0; attemptStart = nil; lastSeconds = 0 }) }
    private var testDate: Binding<Date> { Binding(get: { Date(timeIntervalSince1970: testTimestamp) }, set: { testTimestamp = $0.timeIntervalSince1970 }) }
    private var weeks: [PoliceTrainingWeek] {
        PoliceTrainingProgram.weeks(today: Date(), testDate: testDate.wrappedValue, beginner: level == "Beginner", assessment: selected.assessment)
    }
    private var trainingPlan: WorkoutPlan {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: testDate.wrappedValue)).day ?? 0
        return selected.conditioningPlan(beginner: level == "Beginner" || (0...7).contains(days))
    }
    private var practiceRecords: [String: Int] { (try? JSONDecoder().decode([String: Int].self, from: practiceData)) ?? [:] }
    private var bestSeconds: Int { practiceRecords[selected.id] ?? (selected.id == "nwpd" ? legacyBest : 0) }
    private func recordPractice(_ seconds: Int) {
        var records = practiceRecords
        if bestSeconds == 0 || seconds < bestSeconds { records[selected.id] = seconds }
        if let data = try? JSONEncoder().encode(records) { practiceData = data }
    }
    var body: some View {
        Form {
                Section("Recruitment goal") {
                    Picker("Agency", selection: selection) {
                        ForEach(PoliceAgency.all) { item in Text(item.displayName).tag(item.id) }
                    }.accessibilityIdentifier("policeAgencyPicker")
                    Picker("Training level", selection: $level) { Text("Beginner").tag("Beginner"); Text("Intermediate").tag("Intermediate") }
                    DatePicker("Target test date", selection: testDate, displayedComponents: .date)
                    Text("\(max(0, Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: testDate.wrappedValue).day ?? 0)) days until target date")
                }
                Section("Official requirements · \(selected.assessment.rawValue)") {
                    Text(selected.name).font(.headline)
                    ForEach(selected.requirements, id: \.self) { requirement in Text(requirement) }
                    if let url = URL(string: selected.source) { Link("Official recruitment requirements", destination: url) }
                    if let extra = selected.additionalSource, let url = URL(string: extra) { Link("Additional official assessment information", destination: url) }
                    Text("Source snapshot checked \(PoliceAgency.checkedDate). Standards may change; confirm with your recruiter. RepVoice is independent of these agencies.").font(.caption).foregroundStyle(.secondary)
                }
                Section("Conditioning plan") {
                    Text(selected.trainingFocus).font(.subheadline.bold())
                    Text("Within a week of the target date, this starter plan uses its easier volume. Build gradually with recovery days. Practice official courses with qualified supervision; do not recreate obstacles or use heavy loads without instruction.")
                    Button { openedWorkout = trainingPlan } label: {
                        Label("Open conditioning workout", systemImage: "play.circle.fill").font(.headline)
                    }.tint(AppStyle.lime).accessibilityIdentifier("policeOpenConditioning")
                    Button("Load conditioning workout on Home") { onSelect(trainingPlan) }.font(.subheadline)
                }
                Section("Training calendar · up to 12 weeks") {
                    if weeks.isEmpty { Text("Select a future assessment date to see suggested training weeks.") }
                    ForEach(weeks) { week in
                        DisclosureGroup {
                            ForEach(Array(week.sessions.enumerated()), id: \.offset) { index, session in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Session \(index + 1) · \(session.title)").font(.headline)
                                    Text(session.summary).font(.subheadline).foregroundStyle(.secondary)
                                    if session.isRecoveryDay {
                                        Label("Recovery day · no workout required", systemImage: "moon.zzz").font(.caption).foregroundStyle(.secondary)
                                    } else {
                                        Text("\(session.minutes) min estimated · \(session.movements.count) movements").font(.caption).foregroundStyle(.secondary)
                                        Button {
                                            openedWorkout = session.workout(agency: selected, week: week.number, session: index + 1)
                                        } label: {
                                            Label("Open workout", systemImage: "play.circle.fill").font(.subheadline.bold())
                                        }.buttonStyle(.borderless).tint(AppStyle.lime)
                                            .accessibilityLabel("Open week \(week.number), session \(index + 1): \(session.title)")
                                            .accessibilityIdentifier("policeWeek\(week.number)Session\(index + 1)")
                                    }
                                }.padding(.vertical, 4)
                            }
                            Text("Space these sessions out. Take recovery days between harder workouts.").font(.caption).foregroundStyle(.secondary)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Week \(week.number) · \(week.phase)")
                                Text("\(week.starts.formatted(date: .abbreviated, time: .omitted)) – \(week.ends.formatted(date: .abbreviated, time: .omitted))").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Text("Suggested conditioning only, not official test standards or a pass prediction. Refresh the rolling calendar as your test approaches.").font(.caption).foregroundStyle(.secondary)
                }
                if let practiceLabel = selected.practiceLabel {
                    Section("Practice timing · \(practiceLabel)") {
                        if let attemptStart { Text(attemptStart, style: .timer).monospacedDigit(); Button("Stop & record time") { lastSeconds = max(1, Int(Date().timeIntervalSince(attemptStart))); recordPractice(lastSeconds); self.attemptStart = nil } }
                        else { Button("Start practice stopwatch") { attemptStart = Date() } }
                        if lastSeconds > 0 { Text("Last practice: \(lastSeconds / 60):\(String(format: "%02d", lastSeconds % 60))") }
                        if bestSeconds > 0 { Text("Best recorded practice: \(bestSeconds / 60):\(String(format: "%02d", bestSeconds % 60))") }
                        Text("Practice times are stored separately by agency. They are not a pass or readiness certification.").font(.caption).foregroundStyle(.secondary)
                    }
                }
        }.navigationTitle("Police fitness preparation").repVoiceBack()
            .fullScreenCover(item: $openedWorkout) { plan in
                PolicePlannedWorkoutView(plan: plan, onSave: onSave, history: history)
            }
    }
}


/// Reuses the Home session controller and save path; dismissal returns to the calendar.
private struct PolicePlannedWorkoutView: View {
    @Environment(\.dismiss) private var dismiss
    let plan: WorkoutPlan
    let onSave: (WorkoutPlan, [Exercise], Date, Date) -> Bool
    var history: [WorkoutEntry] = []
    @State private var sessionOpen = false
    @State private var saved = false
    @State private var backRequest = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(plan.title).font(.title2.bold())
                    Text(plan.subtitle).font(.subheadline).foregroundStyle(.secondary)
                    if saved && !sessionOpen {
                        Label("Workout saved to your history", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(AppStyle.lime).accessibilityIdentifier("policeWorkoutSaved")
                        Button("Return to training calendar") { dismiss() }.buttonStyle(SessionButtonStyle())
                    }
                    HomeCoachCard(plan: plan, sessionOpen: $sessionOpen, onSave: { plan, movements, start, end in
                        let success = onSave(plan, movements, start, end)
                        if success { saved = true }
                        return success
                    }, selectionHint: "Connect headphones and start the coach once, or train without voice. Finish and save to keep your results.", backRequest: backRequest, onBack: { dismiss() }, askTargetOnStart: false, history: history)
                    if !sessionOpen {
                        Text("PLANNED MOVEMENTS").font(.caption.bold()).foregroundStyle(.secondary)
                        ForEach(plan.exercises) { exercise in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(exercise.name).font(.headline)
                                Text(exercise.prescription).font(.subheadline).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(12)
                                .background(AppStyle.card, in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }.padding(20)
            }.background(AppStyle.background.ignoresSafeArea())
                .navigationTitle("Planned workout").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        RepVoiceBackButton { if sessionOpen { backRequest += 1 } else { dismiss() } }
                    }
                }
        }.interactiveDismissDisabled(sessionOpen)
            .onChange(of: sessionOpen) { _, active in if active { saved = false } }
    }
}
