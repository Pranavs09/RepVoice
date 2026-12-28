import SwiftUI

struct ContentView: View {
    @StateObject private var store = WorkoutStore()
    @StateObject private var watchSync = WatchSyncService()
    @StateObject private var customStore = CustomWorkoutStore()
    @AppStorage("repvoice.watch.sync") private var watchEnabled = false
    @AppStorage("repvoice.health.autoExport") private var autoExport = false
    @AppStorage("repvoice.onboarded") private var onboarded = false
    @AppStorage("repvoice.goal") private var goal = "Strength"
    @AppStorage("repvoice.coach.equipment") private var preferredEquipment = ""
    @AppStorage("repvoice.coach.experience") private var experience = ""
    @AppStorage("repvoice.coach.minutes") private var preferredMinutes = 0
    @State private var navigation = RepVoiceNavigation()
    @State private var showSettings = false
    @State private var showActiveWorkoutNotice = false
    @State private var homePlan: WorkoutPlan?
    @State private var defaultPlan = CustomWorkoutSettings().makePlan()
    @State private var homeSessionOpen = false
    @State private var healthStatus = ""
    @State private var exporting = false
    @State private var healthQueue: [UUID] = []

    private var recommended: WorkoutPlan { homePlan ?? defaultPlan }

    private var selectedTab: Binding<RepVoiceTab> {
        Binding(get: { navigation.selected }, set: { selectTab($0) })
    }

    var body: some View {
        TabView(selection: selectedTab) {
            NavigationStack {
                HomeView(plan: recommended, entries: store.entries, storageIssue: store.storageIssue,
                         sessionOpen: $homeSessionOpen, onChooseWorkout: { selectTab(.workouts) },
                         onSettings: { if !homeSessionOpen { showSettings = true } }, onSave: saveHomeSession)
            }
            .tabItem { Label(RepVoiceTab.home.title, systemImage: RepVoiceTab.home.icon) }.tag(RepVoiceTab.home)

            NavigationStack {
                WorkoutsView(store: customStore, selectedTitle: recommended.title, hasSelectedPlan: homePlan != nil,
                             onSelect: { loadOnHome($0) }, onReset: { loadOnHome(nil) })
            }
            .tabItem { Label(RepVoiceTab.workouts.title, systemImage: RepVoiceTab.workouts.icon) }.tag(RepVoiceTab.workouts)

            NavigationStack { FormCheckHubView() }
                .tabItem { Label(RepVoiceTab.form.title, systemImage: RepVoiceTab.form.icon) }.tag(RepVoiceTab.form)

            NavigationStack {
                ProgressDashboard(entries: store.entries, storageIssue: store.storageIssue, healthStatus: healthStatus,
                                  exporting: exporting, onExport: exportHealth, onDelete: { store.remove($0) })
            }
            .tabItem { Label(RepVoiceTab.progress.title, systemImage: RepVoiceTab.progress.icon) }.tag(RepVoiceTab.progress)

            NavigationStack {
                ExamPrepView(onSelect: { loadOnHome($0) }, onSave: saveHomeSession, history: store.entries)
            }
            .tabItem { Label(RepVoiceTab.examPrep.title, systemImage: RepVoiceTab.examPrep.icon) }.tag(RepVoiceTab.examPrep)
        }
        .tint(AppStyle.lime)
        .preferredColorScheme(.dark)
        .alert("Workout in progress", isPresented: $showActiveWorkoutNotice) {
            Button("Keep training", role: .cancel) {}
        } message: {
            Text("Finish and save or explicitly discard your Home workout before switching tabs. Your current progress has not changed.")
        }
        .task { RestLiveActivityService.clearOrphansAtLaunch(); watchSync.onImported = { entry in if autoExport { exportHealth(entry) } }; watchSync.connect(store: store, enabled: watchEnabled) }
        .onChange(of: goal, initial: true) { _, _ in refreshRecommendation() }
        .onChange(of: preferredEquipment) { _, _ in refreshRecommendation() }
        .onChange(of: experience) { _, _ in refreshRecommendation() }
        .onChange(of: preferredMinutes) { _, _ in refreshRecommendation() }
        .onChange(of: watchEnabled) { _, enabled in watchSync.setEnabled(enabled) }
        .onReceive(store.$entries) { _ in Task { @MainActor in watchSync.publish() } }
        .fullScreenCover(isPresented: Binding(get: { !onboarded }, set: { onboarded = !$0 })) {
            OnboardingView().interactiveDismissDisabled()
        }
        .sheet(isPresented: $showSettings) {
            NavigationStack {
                SettingsView(onProfileSaved: { homePlan = nil })
                    .toolbar { ToolbarItem(placement: .topBarLeading) { RepVoiceBackButton { showSettings = false } } }
            }
        }
    }

    private func refreshRecommendation() {
        let preferences = CoachPreferences(equipment: preferredEquipment, experience: experience, minutes: preferredMinutes)
        var settings = CustomWorkoutSettings()
        settings.goal = FitnessGoal.resolve(goal)
        settings.equipment = preferences.equipment ?? .bodyweight
        settings.level = preferences.experience ?? .beginner
        settings.minutes = preferences.minutes ?? 25
        defaultPlan = settings.makePlan()
    }
    private func selectTab(_ destination: RepVoiceTab) {
        if !navigation.select(destination, homeWorkoutActive: homeSessionOpen) {
            showActiveWorkoutNotice = true
        }
    }

    private func loadOnHome(_ plan: WorkoutPlan?) {
        guard !homeSessionOpen else { showActiveWorkoutNotice = true; return }
        homePlan = plan
        selectTab(.home)
    }

    private func saveHomeSession(_ plan: WorkoutPlan, _ completed: [Exercise], _ start: Date, _ end: Date) -> Bool {
        guard let entry = store.log(plan, completed: completed, start: start, end: end) else { return false }
        if autoExport { exportHealth(entry) }
        return true
    }

    private func exportHealth(_ entry: WorkoutEntry) {
        guard entry.healthExported != true, !healthQueue.contains(entry.id) else { return }
        healthQueue.append(entry.id)
        guard !exporting else { return }
        exporting = true
        Task {
            defer { exporting = false }
            while let id = healthQueue.first {
                if let latest = store.entries.first(where: { $0.id == id }), latest.healthExported != true {
                    do {
                        try await HealthExportService.export(latest)
                        healthStatus = store.markHealthExported(id) ? "Saved workout to Apple Health." : "Apple Health export succeeded; local export status could not be saved."
                    } catch { healthStatus = error.localizedDescription }
                }
                healthQueue.removeFirst()
            }
        }
    }
}
