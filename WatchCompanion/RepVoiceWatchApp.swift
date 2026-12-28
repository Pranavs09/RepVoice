import SwiftUI
import Combine
import WatchConnectivity
import WatchKit

@main struct RepVoiceWatchApp: App {
    @StateObject private var model = WatchWorkoutViewModel()
    var body: some Scene { WindowGroup { WatchWorkoutView(model: model) } }
}

@MainActor final class WatchWorkoutViewModel: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var draft: WatchSessionDraft?
    @Published private(set) var saved: [WatchWorkoutPayload] = []
    @Published private(set) var phoneSessions = 0
    @Published private(set) var phoneMinutes = 0
    @Published private(set) var syncEnabled = false
    @Published private(set) var issue = ""
    @Published var reps = 10
    @Published var movement = "Self-directed exercise"
    @Published var recordWeight = false
    @Published var kg = 5.0
    private let key = "repvoice.watch.workouts.v1"
    private let draftKey = "repvoice.watch.active.v1"
    private var restTask: Task<Void, Never>?
    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: key) {
            if let entries = try? JSONDecoder().decode([WatchWorkoutPayload].self, from: data) { saved = entries }
            else { issue = "Could not read saved workouts. Existing data was not overwritten." }
        }
        if let data = UserDefaults.standard.data(forKey: draftKey), let item = try? JSONDecoder().decode(WatchSessionDraft.self, from: data), item.valid, !saved.contains(where: { $0.id == item.id }) {
            draft = item; movement = item.selection; scheduleRest()
        }
        if WCSession.isSupported() { WCSession.default.delegate = self; WCSession.default.activate() }
    }
    func start() { guard draft == nil, issue.isEmpty else { return }; draft = WatchSessionDraft(id: UUID(), startedAt: Date(), selection: movement); persistDraft() }
    func selectMovement(_ name: String) {
        movement = name
        if var item = draft { item.select(name); draft = item; persistDraft(); scheduleRest() }
    }
    func log() {
        guard var item = draft, item.log(reps, kg: recordWeight ? kg : nil) else { return }
        draft = item; persistDraft(); scheduleRest()
    }
    func undo() {
        guard var item = draft else { return }; item.undoSelected(); draft = item; persistDraft(); scheduleRest()
    }
    func finish() {
        guard let item = draft, issue.isEmpty else { return }
        guard let payload = item.payload() else { issue = "Session cannot be saved. Confirm it has recorded sets and is under 12 hours."; return }
        let updated = [payload] + saved
        guard let data = try? JSONEncoder().encode(updated) else { issue = "Could not save session."; return }
        UserDefaults.standard.set(data, forKey: key); saved = updated; discard(); sync(payload)
    }
    func discard() { draft = nil; restTask?.cancel(); persistDraft(); if issue.hasPrefix("Session cannot") { issue = "" } }
    private func persistDraft() { if let draft, let data = try? JSONEncoder().encode(draft) { UserDefaults.standard.set(data, forKey: draftKey) } else { UserDefaults.standard.removeObject(forKey: draftKey) } }
    private func scheduleRest() {
        restTask?.cancel()
        guard let deadline = draft?.restUntil, deadline > Date() else { return }
        restTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow)))
            guard !Task.isCancelled, let self, self.draft?.restUntil == deadline else { return }
            WKInterfaceDevice.current().play(.notification)
        }
    }
    func syncSaved() { for item in saved.prefix(100) { sync(item) } }
    private func sync(_ item: WatchWorkoutPayload) {
        guard syncEnabled, WCSession.isSupported(), WCSession.default.activationState == .activated, let data = try? JSONEncoder().encode(item) else { return }
        WCSession.default.transferUserInfo(["repvoiceWorkout": data])
    }
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let context = session.receivedApplicationContext
        let enabled = context["enabled"] as? Bool ?? false, count = context["sessions"] as? Int ?? 0, minutes = context["minutes"] as? Int ?? 0
        Task { @MainActor [weak self] in self?.update(enabled, count, minutes) }
    }
    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String : Any]) {
        let enabled = applicationContext["enabled"] as? Bool ?? false, count = applicationContext["sessions"] as? Int ?? 0, minutes = applicationContext["minutes"] as? Int ?? 0
        Task { @MainActor [weak self] in self?.update(enabled, count, minutes) }
    }
    private func update(_ enabled: Bool, _ count: Int, _ minutes: Int) { syncEnabled = enabled; phoneSessions = enabled ? count : 0; phoneMinutes = enabled ? minutes : 0 }
}
struct WatchWorkoutView: View {
    @ObservedObject var model: WatchWorkoutViewModel
    @State private var confirmDiscard = false
    private let movements = ["Self-directed exercise", "Bodyweight squat", "Push-up", "Dumbbell biceps curl", "Dumbbell shoulder press", "Goblet squat", "Dumbbell floor press", "Dumbbell row"]
    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                Text("REPVOICE").font(.headline).foregroundStyle(.green)
                if !model.issue.isEmpty { Text(model.issue).font(.caption) }
                if let draft = model.draft {
                    Picker("Movement", selection: Binding(get: { model.movement }, set: { model.selectMovement($0) })) { ForEach(movements, id: \.self) { Text($0).tag($0) } }
                    Text(draft.selection).font(.headline)
                    Text(draft.startedAt, style: .timer).monospacedDigit()
                    Stepper("Reps: \(model.reps)", value: $model.reps, in: 1...100)
                    Toggle("Weight (kg)", isOn: $model.recordWeight)
                    if model.recordWeight { Stepper("\(model.kg, format: .number.precision(.fractionLength(0...1))) kg", value: $model.kg, in: 0...500, step: 0.5) }
                    Button("Log set") { model.log() }
                    Text("\(draft.selectedSets.count) sets here · \(draft.sets.count) total")
                    if let rest = draft.restUntil { TimelineView(.periodic(from: .now, by: 1)) { context in Text("Rest: \(max(0, Int(ceil(rest.timeIntervalSince(context.date)))))s").monospacedDigit() } }
                    Button("Undo set") { model.undo() }.disabled(draft.selectedSets.isEmpty)
                    Button("Finish & save") { model.finish() }.disabled(draft.sets.isEmpty)
                    Button("Discard", role: .destructive) { confirmDiscard = true }
                } else {
                    Picker("Movement", selection: $model.movement) { ForEach(movements, id: \.self) { Text($0).tag($0) } }
                    Button("Start session") { model.start() }
                    Text("Watch: \(model.saved.count) saved sessions").font(.caption)
                    if model.syncEnabled { Text("iPhone: \(model.phoneSessions) sessions · \(model.phoneMinutes) min").font(.caption); Button("Sync saved workouts") { model.syncSaved() } }
                    else { Text("Works offline. Enable Watch sync in RepVoice on iPhone to share.").font(.caption2) }
                    Text("Local strength logging; heart rate and calories are not collected.").font(.caption2)
                }
            }
        }.confirmationDialog("Discard current session?", isPresented: $confirmDiscard) { Button("Discard", role: .destructive) { model.discard() } }
    }
}
