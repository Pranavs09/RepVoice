import SwiftUI
import AVFoundation

/// Primary workout and voice entry point. All actions share the same session state.
struct HomeCoachCard: View {
    let plan: WorkoutPlan
    @Binding var sessionOpen: Bool
    let onSave: (WorkoutPlan, [Exercise], Date, Date) -> Bool
    var selectionHint = "Connect headphones, start once, and talk between spoken cues. Select another workout below to change the plan."
    var backRequest = 0
    var onBack: (() -> Void)? = nil
    var askTargetOnStart = true
    var history: [WorkoutEntry] = []
    @State private var exitAfterDiscard = false
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model = WorkoutSessionViewModel(plan: WorkoutLibrary.plans[0])
    @StateObject private var coach = VoiceCoachViewModel()
    @AppStorage("repvoice.voice.autoRest") private var automaticRest = true
    @AppStorage("repvoice.weight.unit") private var weightUnit = "kg"
    @AppStorage("repvoice.coach.background") private var backgroundVoice = false
    @State private var reps = 10
    @State private var weight = 0.0
    @State private var useWeight = false
    @State private var command = ""
    @State private var discard = false
    @State private var saveError = false
    @State private var catalog: [CatalogExercise] = []
    @State private var cameraOpen = false
    @StateObject private var form = SquatFormViewModel()
    @State private var savedSummary = ""
    @State private var showSummary = false
    @State private var estimate: Int?
    @State private var estimateID: UUID?
    @State private var cameraReview = false
    @State private var typedAnswerTask: Task<Void, Never>?
    @State private var typedAnswer = ""
    @State private var thinking = false
    private var manualMode: Bool { sessionOpen && model.session.coachingMode == .manual }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: manualMode ? "figure.strengthtraining.traditional" : "waveform.circle.fill").font(.system(size: 48)).foregroundStyle(AppStyle.lime).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(manualMode ? "YOUR WORKOUT" : "YOUR PERSONAL TRAINER").font(.caption.bold()).tracking(1).foregroundStyle(AppStyle.lime)
                    Text(manualMode ? "Workout in progress" : (coach.active ? "Coaching session" : "Train with your coach")).font(.title2.bold())
                    Text(manualMode ? "Manual mode · Microphone off" : (CoachAnswerService.available ? "On-device AI + workout guidance" : "Basic offline coach · Apple Intelligence unavailable")).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            if !sessionOpen {
                Text("Today’s session: \(plan.title)").font(.headline)
                Text("\(plan.duration) min estimated · \(plan.exercises.count) movements").font(.caption).foregroundStyle(.secondary)
                Button { start(voice: true) } label: { Label("Call AI coach", systemImage: "phone.fill") }.buttonStyle(SessionButtonStyle()).accessibilityIdentifier("homeCallCoach")
                Button("Start without voice") { start(voice: false) }.font(.subheadline).accessibilityIdentifier("startManualWorkout")
                Text(selectionHint).font(.caption).foregroundStyle(.secondary)
            } else {
                HStack {
                    Text(model.session.plan.title).font(.headline)
                    Spacer()
                    if let started = model.session.startedAt { Text(started, style: .timer).monospacedDigit().font(.caption).foregroundStyle(.secondary) }
                }
                if let minutes = model.session.remainingBudgetMinutes() {
                    TimelineView(.periodic(from: .now, by: 30)) { context in
                        Text("Available training time: \(model.session.remainingBudgetMinutes(at: context.date) ?? minutes) min").font(.caption).foregroundStyle(AppStyle.lime)
                    }
                }
                if model.session.coachingMode.showsVoiceControls {
                    Button { if coach.active { coach.stop() } else { cancelTyped(); coach.start(with: model, automaticRest: automaticRest) } } label: {
                        Label(model.session.coachingMode.callActionTitle(isActive: coach.active), systemImage: coach.active ? "phone.down.fill" : "phone.fill")
                    }.buttonStyle(SessionButtonStyle()).accessibilityIdentifier("voiceCallControl")
                    Text(coach.status).font(.caption).foregroundStyle(coach.active ? AppStyle.lime : .secondary).accessibilityLabel("Voice status: \(coach.status)")
                    if !coach.transcript.isEmpty { Text("You: \(coach.transcript)").font(.subheadline) }
                    if !coach.reply.isEmpty { Text("Coach: \(coach.reply)").font(.subheadline) }
                    if !coach.active {
                        HStack {
                            TextField("Ask your coach or log a set", text: $command).submitLabel(.send).onSubmit(sendText)
                            Button("Send", action: sendText).disabled(command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || thinking)
                        }.font(.subheadline)
                        if thinking {
                            HStack { ProgressView(CoachAnswerService.available ? "Thinking on-device…" : "Preparing offline guidance…").font(.caption); Button("Cancel") { cancelTyped(); model.resetAgent() } }
                        }
                        if !typedAnswer.isEmpty { Text("Coach: \(typedAnswer)").font(.subheadline) }
                    }
                }
                if let draft = model.dialogue.draft {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Suggested workout change").font(.headline).foregroundStyle(AppStyle.lime)
                        Text(draft.summary).font(.subheadline)
                        ForEach(draft.upcoming) { movement in
                            VStack(alignment: .leading) { Text(movement.name).font(.subheadline.bold()); Text(movement.prescription).font(.caption).foregroundStyle(.secondary) }
                        }
                        Button("Apply change") { cancelTyped(); coach.performManual { model.approveAdaptation() } }.buttonStyle(SessionButtonStyle())
                        Button("Keep current workout") { cancelTyped(); coach.performManual { model.rejectAdaptation() } }.font(.subheadline)
                    }.padding(12).background(AppStyle.background, in: RoundedRectangle(cornerRadius: 12))
                }
                Toggle("Automatic rest between sets", isOn: $automaticRest).font(.caption).disabled(coach.active)
                Divider()
                if let current = model.session.current {
                    Text("MOVEMENT \(model.session.cursor + 1) OF \(model.session.plan.exercises.count)").font(.caption.bold()).foregroundStyle(AppStyle.lime)
                    Text(current.name).font(.title2.bold())
                    Text(current.prescription).foregroundStyle(.secondary)
                    if let sets = model.session.repSets[current.id] { Text("Recorded: " + sets.map(String.init).joined(separator: ", ") + " reps").font(.subheadline).accessibilityLabel("Recorded sets: " + sets.map { "\($0) repetitions" }.joined(separator: ", ")) }
                    if let item = ExerciseCatalogMatch.find(name: current.name, in: catalog) {
                        NavigationLink { ExerciseInstructionView(exercise: item) } label: { Label("How to perform", systemImage: "book") }.simultaneousGesture(TapGesture().onEnded { coach.stop() })
                    }
                    if model.session.targetActivitySeconds == nil {
                    Stepper("Reps: \(reps)", value: $reps, in: 1...100)
                    Toggle("Record weight", isOn: $useWeight)
                    if useWeight {
                        HStack {
                            TextField("Weight", value: $weight, format: .number).keyboardType(.decimalPad)
                            Picker("Unit", selection: $weightUnit) { Text("kg").tag("kg"); Text("lb").tag("lb") }.pickerStyle(.segmented)
                        }
                    }
                    Button("Log set") { manual(useWeight ? .logWeighted(reps, weightUnit == "lb" ? weight * 0.45359237 : weight) : .log(reps)) }.buttonStyle(SessionButtonStyle()).accessibilityIdentifier("logWorkoutSet")
                    HStack { Button("Undo set") { manual(.undo) }; Spacer(); Button("Rest 60s") { manual(.rest) } }
                    } else {
                        if let deadline = model.session.activityUntil {
                            TimelineView(.periodic(from: .now, by: 1)) { context in
                                let seconds = max(0, Int(ceil(deadline.timeIntervalSince(context.date))))
                                HStack { Text("Movement: \(seconds / 60):\(String(format: "%02d", seconds % 60))").font(.headline.monospacedDigit()); Spacer(); Button("Cancel") { manual(.cancelActivity) } }
                            }
                        } else { Button("Start movement timer") { manual(.startActivity) }.buttonStyle(SessionButtonStyle()) }
                    }
                    HStack {
                        Menu("Replace exercise") {
                            ForEach(model.alternatives) { option in
                                Button("\(option.name) · \(option.equipment)") { cancelTyped(); coach.performManual { model.proposeAlternative(option) } }
                            }
                        }.disabled(model.alternatives.isEmpty || model.session.activityUntil != nil)
                        Spacer()
                        Button("Do later") { cancelTyped(); coach.performManual { model.proposeDefer() } }.disabled(model.session.nextMovement == nil || model.session.activityUntil != nil)
                    }.font(.subheadline)
                    HStack { Button("Next movement") { manual(.advance) }; Spacer(); Button("Mark complete") { manual(.complete) } }
                    if let movement = FormMovement.match(current.name) {
                        Button(cameraOpen ? "Hide form check" : "Check form (beta)") {
                            if cameraOpen { form.stop(); cameraOpen = false } else { form.clearEstimate(); estimateID = current.id; cameraOpen = true }
                        }.accessibilityIdentifier("activeFormCheck")
                        if cameraOpen { inlineForm(movement) }
                    }
                    if let guidance = TrainingInsights.progression(for: current.name, entries: history) {
                        Text(guidance).font(.caption).foregroundStyle(.secondary)
                    }
                } else { Text("You’ve reached the end of the plan.").font(.headline) }
                if let rest = model.session.restUntil {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        let seconds = max(0, Int(ceil(rest.timeIntervalSince(context.date))))
                        HStack { Text("Rest: \(seconds)s").monospacedDigit().font(.headline); Spacer(); Button("Cancel rest") { manual(.cancelRest) } }
                    }
                }
                if !model.message.isEmpty { Text(model.message).font(.caption).foregroundStyle(.secondary) }
                DisclosureGroup("All movements") {
                    ForEach(model.session.plan.exercises) { exercise in
                        Button { cancelTyped(); coach.performManual { model.select(exercise); return model.message } } label: {
                            HStack {
                                Image(systemName: model.session.completed.contains(exercise.id) ? "checkmark.circle.fill" : (model.session.current?.id == exercise.id ? "play.circle.fill" : "circle"))
                                VStack(alignment: .leading) { Text(exercise.name); Text(exercise.prescription).font(.caption).foregroundStyle(.secondary) }
                                Spacer()
                            }.padding(.vertical, 5)
                        }.buttonStyle(.plain)
                    }
                }
                Button("Finish & save") {
                    saveWorkout(returnAfterSave: false)
                }.buttonStyle(SessionButtonStyle()).disabled(!model.session.canSave).opacity(model.session.canSave ? 1 : 0.5)
                Button("Discard session", role: .destructive) { exitAfterDiscard = false; discard = true }
                if manualMode {
                    Button { cancelTyped(); coach.start(with: model, automaticRest: automaticRest) } label: {
                        Label(model.session.coachingMode.callActionTitle(isActive: false), systemImage: "headphones")
                    }.font(.subheadline).accessibilityIdentifier("enableVoiceCoaching")
                } else {
                    Text("Talk naturally: “I only have 20 minutes”, “The bench is taken”, “That was too easy” or “What’s next?”").font(.caption).foregroundStyle(.secondary)
                }
            }
            Text(manualMode ? "General fitness guidance. Stop for pain, dizziness or other concerning symptoms." : "General fitness guidance. Only the optional camera check estimates visible movement; it cannot certify safe form. Stop for pain or dizziness.").font(.caption2).foregroundStyle(.secondary)
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
            .background(AppStyle.card, in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(AppStyle.lime.opacity(0.35)))
            .task { catalog = (try? ExerciseCatalogRepository.load()) ?? [] }
            .onDisappear { coach.stop(); form.stop(); cancelTyped() }
            .onChange(of: scenePhase, initial: true) { _, phase in model.cameraInForeground = phase == .active; if phase == .background { form.stop(); cameraOpen = false; if !backgroundVoice { coach.stop(message: "Coach paused in background.") }; cancelTyped() } }
            .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { _ in if coach.active { coach.stop(message: "Audio interrupted. Tap to resume.") } }
            .onChange(of: backRequest) { _, _ in
                if sessionOpen { exitAfterDiscard = true; discard = true }
            }
            .confirmationDialog(exitAfterDiscard ? "Leave this workout?" : "Discard this session?", isPresented: $discard, titleVisibility: .visible) {
                if exitAfterDiscard && model.session.canSave { Button("Save and go back") { saveWorkout(returnAfterSave: true) } }
                Button(exitAfterDiscard ? "Discard and go back" : "Discard session", role: .destructive) {
                    let returnAfter = exitAfterDiscard; end(); if returnAfter { onBack?() }
                }
                Button("Keep training", role: .cancel) { exitAfterDiscard = false }
            } message: { Text("Unsaved progress will be lost if you discard. You can keep training instead.") }
            .alert("Workout not saved", isPresented: $saveError) { Button("OK", role: .cancel) {} } message: { Text("Your workout is still open. Try again with your device unlocked.") }
             .onChange(of: model.formRequest) { _, _ in
                if let current = model.session.current, FormMovement.match(current.name) != nil { if !cameraOpen { form.clearEstimate() }; estimateID = current.id; cameraOpen = true }
            }
            .onChange(of: model.formStartRequest) { _, _ in
                guard scenePhase == .active, let current = model.session.current, let movement = FormMovement.match(current.name), !form.active else { return }
                estimateID = current.id; cameraOpen = true; startCamera(movement)
            }
            .onChange(of: model.formStopRequest) { _, _ in form.stop(); cameraOpen = false }
            .onChange(of: model.session.current?.id) { _, _ in form.stop(); form.clearEstimate(); cameraOpen = false; model.formObservation = nil; estimate = nil }
            .alert("Session complete", isPresented: $showSummary) { Button("Done", role: .cancel) {} } message: { Text(savedSummary) }
            .alert("Review camera estimate", isPresented: $cameraReview) {
                Button("Log estimated set") { if let estimate, model.session.current?.id == estimateID { let before = model.session.recordedExercises.flatMap { $0.loggedSets ?? [] }.count; manual(.log(estimate)); if model.session.recordedExercises.flatMap({ $0.loggedSets ?? [] }).count > before { form.clearEstimate() } }; estimate = nil }
                Button("Cancel", role: .cancel) { estimate = nil }
            } message: { Text("Confirm the estimated \(estimate ?? 0) repetitions before logging.") }
    }
    private func startCamera(_ movement: FormMovement) {
        guard scenePhase == .active else { return }
        form.sharedAudio = true
        let voice = coach, workout = model
        form.onMeasuredCue = { [weak voice] cue in voice?.measuredCue(cue) }
        form.onObservation = { [weak workout] observation in workout?.formObservation = observation }
        form.start(movement: movement)
    }
    @ViewBuilder private func inlineForm(_ movement: FormMovement) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Live form check · beta").font(.headline)
            Text(movement.setup + " " + movement.guidance + " Measurements cannot certify safe form.").font(.caption)
            if let capture = form.captureSession { CameraPreview(session: capture).frame(height: 240).clipShape(RoundedRectangle(cornerRadius: 14)) }
            Text(form.status).font(.caption)
            if let angle = form.angle { Text("Estimated \(movement.angleLabel.lowercased()) angle: \(Int(angle.rounded()))°") }
            else if form.active { Text("Tracking uncertain. No rep counted.").font(.caption) }
            Text("\(form.counter.reps) estimated reps").font(.headline)
            if let cue = form.feedback { Text(cue).font(.caption).foregroundStyle(AppStyle.lime) }
            Toggle("Speak estimated reps during coaching", isOn: $form.announceReps).disabled(!coach.active)
            Button(form.active ? "Stop camera" : "Start camera") {
                if form.active { form.stop() } else {
                    startCamera(movement)
                }
            }.buttonStyle(SessionButtonStyle())
            if !form.active && (1...100).contains(form.counter.reps) && form.counter.movement == movement {
                Button("Review estimated set") { estimate = form.counter.reps; cameraReview = true }
            }
            Text("Camera is optional, runs locally, and stops when you leave this movement. Confirm estimated reps before logging.").font(.caption2)
        }.padding(12).background(AppStyle.background, in: RoundedRectangle(cornerRadius: 12))
    }
    private func saveWorkout(returnAfterSave: Bool) {
        guard let start = model.session.startedAt, model.session.canSave else { return }
        let wasCoaching = coach.active
        coach.stop(); form.stop(); cancelTyped()
        let summary = TrainingInsights.summary(title: model.session.plan.title, exercises: model.session.recordedExercises)
        if onSave(model.session.plan, model.session.recordedExercises, start, Date()) {
            end(); if wasCoaching { coach.speakSummary(summary) }; if returnAfterSave { onBack?() } else { savedSummary = summary; showSummary = true }
        } else { saveError = true }
    }
    private func start(voice: Bool) {
        cancelTyped(); model.reset(to: plan); model.history = history; model.start(coachingMode: voice ? .voice : .manual); sessionOpen = true
        if voice { coach.start(with: model, automaticRest: automaticRest, askTarget: askTargetOnStart) }
    }
    private func manual(_ action: CoachCommand) {
        cancelTyped(); coach.performManual { model.performVoice(action, autoRest: automaticRest) }
    }
    private func end() { coach.stop(); form.stop(); form.clearEstimate(); cameraOpen = false; estimate = nil; cancelTyped(); model.reset(to: plan); sessionOpen = false; command = "" }
    private func cancelTyped() { typedAnswerTask?.cancel(); typedAnswerTask = nil; thinking = false; typedAnswer = "" }
    private func sendText() {
        let text = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !thinking, !coach.active, model.session.coachingMode.showsVoiceControls else { return }
        command = ""
        thinking = true
        typedAnswerTask = Task { @MainActor in
            let answer = await model.handleUserText(text, autoRest: automaticRest)
            guard !Task.isCancelled else { return }
            typedAnswer = answer; thinking = false
        }
    }
}
