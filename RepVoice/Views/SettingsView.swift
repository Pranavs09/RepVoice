import SwiftUI

struct SettingsView: View {
    let onProfileSaved: () -> Void
    @AppStorage("repvoice.preferredName") private var preferredName = ""
    @AppStorage("repvoice.goal") private var goal = "Strength"
    @AppStorage("repvoice.coach.personality") private var personality = CoachPersonality.supportive.rawValue
    @AppStorage("repvoice.voice.autoRest") private var automaticRest = true
    @AppStorage("repvoice.weight.unit") private var weightUnit = "kg"
    @AppStorage("repvoice.weeklyGoal") private var weeklyGoal = 3
    @AppStorage("repvoice.watch.sync") private var watchEnabled = false
    @AppStorage("repvoice.health.autoExport") private var autoExport = false
    @State private var showProfile = false

    @AppStorage("repvoice.coach.equipment") private var preferredEquipment = ""
    @AppStorage("repvoice.coach.experience") private var experience = ""
    @AppStorage("repvoice.coach.minutes") private var preferredMinutes = 0
    @AppStorage("repvoice.coach.background") private var backgroundVoice = false
    @AppStorage("repvoice.rest.notifications") private var restNotifications = false
    @AppStorage("repvoice.rest.liveActivity") private var liveActivity = false
    @State private var notificationStatus = ""
    @State private var healthAccessStatus = ""
    var body: some View {
        List {
            Section("Profile") {
                LabeledContent("Preferred name", value: preferredName.isEmpty ? "Not set" : preferredName)
                LabeledContent("Fitness focus", value: FitnessGoal.resolve(goal).rawValue)
                Button("Edit profile & focus") { showProfile = true }
                    .accessibilityIdentifier("settingsEditProfile")
            }
            Section("Coach & training") {
                Picker("Coach style", selection: $personality) {
                    ForEach(CoachPersonality.allCases) { style in Text(style.rawValue).tag(style.rawValue) }
                }.accessibilityIdentifier("settingsCoachStyle")
                Picker("Usual equipment", selection: $preferredEquipment) {
                    Text("Ask each session").tag("")
                    ForEach(TrainingEquipment.allCases) { Text($0.rawValue).tag($0.rawValue) }
                }
                Picker("Experience", selection: $experience) {
                    Text("Not set").tag("")
                    ForEach(TrainingLevel.allCases) { Text($0.rawValue).tag($0.rawValue) }
                }
                Picker("Usual workout length", selection: $preferredMinutes) {
                    Text("Ask each session").tag(0)
                    ForEach([10, 15, 20, 25, 30, 40, 45, 60], id: \.self) { Text("\($0) min").tag($0) }
                }
                Text("These preferences guide recommendations. The coach still checks today's availability and recovery.").font(.caption)
                Toggle("Automatic rest between sets", isOn: $automaticRest)
                Toggle("Continue active voice call when locked (beta)", isOn: $backgroundVoice)
                Text("Only an explicitly started call can continue. Camera stops in background. Use End call before locking to turn off the microphone; iOS may interrupt voice recognition.").font(.caption).foregroundStyle(.secondary)
                Toggle("Lock-screen rest reminders", isOn: $restNotifications)
                    .onChange(of: restNotifications) { _, enabled in
                        if enabled { Task { let granted = await RestNotificationService.request(); if !granted { restNotifications = false }; notificationStatus = granted ? "Reminders enabled." : "Notifications not authorized." } }
                        else { notificationStatus = "Reminders disabled." }
                    }
                if !notificationStatus.isEmpty { Text(notificationStatus).font(.caption) }
                if RestLiveActivityService.available { Toggle("Show rest countdown on Lock Screen", isOn: $liveActivity) }
                else { Text("Live countdown requires the RepVoiceFull build and Live Activities enabled in iOS.").font(.caption).foregroundStyle(.secondary) }
                Picker("Weight unit", selection: $weightUnit) { Text("kg").tag("kg"); Text("lb").tag("lb") }
                Stepper("Weekly goal: \(weeklyGoal) sessions", value: $weeklyGoal, in: 1...7)
            }
            Section("Apple Health") {
                Button("Connect Apple Health") {
                    Task { do { try await HealthExportService.authorize(); healthAccessStatus = "Workout sharing authorized." } catch { healthAccessStatus = error.localizedDescription } }
                }
                if !healthAccessStatus.isEmpty { Text(healthAccessStatus).font(.caption) }
                Toggle("Export new workouts automatically", isOn: $autoExport)
                Text("Use the RepVoiceFull scheme for the configured HealthKit entitlement, then authorize sharing. Only recorded workout type and times are exported; no estimated calories or heart rate are invented.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Apple Watch · Optional setup") {
                Toggle("Sync with paired RepVoice Watch app", isOn: $watchEnabled)
                Text("The RepVoiceFull scheme embeds the Watch app. RepVoiceWatch is also a separate run scheme. Shares workout summaries and imports Watch sets when enabled.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Privacy") {
                Text("Workout history and settings are stored locally. Speech recognition requires on-device support. RepVoice does not save microphone recordings or camera frames. No account or paid API is required.")
                Text("Apple Health exports are opt-in. Deleting local history does not delete an exported Apple Health workout; manage it in Apple Health separately.")
            }
            Section("Exercise content") {
                Link("Exercise data by RepDB (repdb.co)", destination: URL(string: "https://repdb.co")!)
                Link("Dataset license", destination: URL(string: "https://github.com/RepDB/exercise-dataset/blob/main/LICENSE-DATA.md")!)
            }
            Section("Safety") {
                Text("RepVoice provides general fitness guidance, not medical advice. Camera tracking is experimental and cannot certify form or prevent injury.")
            }
        }
        .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showProfile) {
            OnboardingView(onCancel: { showProfile = false }, onFinish: { onProfileSaved(); showProfile = false })
        }
    }
}
