import Foundation
import Combine

@MainActor final class WorkoutSessionViewModel: ObservableObject {
    @Published private(set) var session: WorkoutSession
    @Published private(set) var message = ""
    @Published private(set) var dialogue = AdaptiveCoach()
    private var conversation: [String] = []
    private var greeted = false
    private let agent = CoachAnswerService()
    private var clarification = CoachClarificationGuard()
    var history: [WorkoutEntry] = []
    var preferences: CoachPreferences {
        .init(equipment: UserDefaults.standard.string(forKey: "repvoice.coach.equipment") ?? "", experience: UserDefaults.standard.string(forKey: "repvoice.coach.experience") ?? "", minutes: UserDefaults.standard.integer(forKey: "repvoice.coach.minutes"))
    }
    var agentContext: String { session.trainerContext + " " + preferences.context + " " + TrainingInsights.context(entries: history, current: session.current?.name) }
    @Published private(set) var formRequest = 0
    @Published private(set) var formStopRequest = 0
    @Published private(set) var formStartRequest = 0
    var cameraInForeground = true
    private var formOfferID: UUID?
    var formObservation: String? = nil
    /// Same pipeline for speech and text, with deterministic safety and action handling.
    func resetAgent() { agent.reset() }
    func handleUserText(_ text: String, autoRest: Bool) async -> String {
        guard !Task.isCancelled, session.startedAt != nil else { return "Start a workout first." }
        guard text.count <= 500 else { return "Please ask in a shorter sentence." }
        let q = ExerciseAlternatives.normalized(text)
        let parsed = CoachCommand.parse(text)
        if parsed == .safety || parsed == .stop { formOfferID = nil; formStopRequest += 1; return routeUserText(text, autoRest: autoRest) ?? perform(parsed) }
        if ["check my form", "can you check my form", "watch my form", "count my reps", "start form check"].contains(q) {
            guard let exercise = session.current, FormMovement.match(exercise.name) != nil else { return "Camera measurements aren't supported for this movement. I can give a general technique tip instead." }
            guard cameraInForeground else { return "Unlock RepVoice before starting a camera check." }
            formOfferID = exercise.id; formRequest += 1
            return "I can estimate visible movement and reps. Position your phone securely, then say start camera or tap Start camera."
        }
        if ["start camera", "yes start camera", "turn on camera"].contains(q) {
            guard cameraInForeground else { return "Unlock RepVoice before starting a camera check." }
            guard let current = session.current, formOfferID == current.id, FormMovement.match(current.name) != nil else { return "Ask me to check your form first, or open the form check on screen." }
            formOfferID = nil; formStartRequest += 1
            return "Starting the camera check, if you allow camera access."
        }
        if ["stop watching my form", "stop camera", "stop form check"].contains(q) { formOfferID = nil; formStopRequest += 1; return "Camera check stopped." }
        if ["how was my form", "how was my last set", "how is my form"].contains(q) {
            return formObservation ?? "I don't have a current camera measurement. You can start a supported form check, or ask for a technique tip."
        }
        if ["what did i lift last time", "what weight should i use", "what weight did i use last time", "how much weight last time"].contains(q), let name = session.current?.name {
            return TrainingInsights.progression(for: name, entries: history) ?? "No matching weight has been logged yet. Start with a comfortable load."
        }
        // Probe the deterministic dialogue without committing. Let the model help
        // with unclear replies, but do not normalize approvals or set logging.
        var trial = dialogue; var trialSession = session
        let preview = trial.respond(text, session: &trialSession)
        let ambiguous = preview == nil || (dialogue.stage != .idle && trial.stage == dialogue.stage && trial.draft == nil)
        if CoachAnswerService.available && dialogue.draft == nil && parsed == .question && ambiguous {
            let result = await agent.interpret(text, context: agentContext, exercise: session.current?.name, previous: conversationContext, stage: String(describing: dialogue.stage))
            guard !Task.isCancelled else { return "" }
            if let request = result.planningRequest, let normalized = CoachPlanningIntent.validated(request, stage: dialogue.stage, original: text), let answer = routeUserText(normalized, autoRest: autoRest) { return answer }
            if let answer = routeUserText(text, autoRest: autoRest) { return answer }
            return resolveInterpretation(result, question: text)
        }
        if let answer = routeUserText(text, autoRest: autoRest) { return answer }
        let result = await agent.interpret(text, context: agentContext, exercise: session.current?.name, previous: conversationContext, stage: String(describing: dialogue.stage))
        guard !Task.isCancelled else { return "" }
        return resolveInterpretation(result, question: text)
    }
    func openingGreeting(name: String, askTarget: Bool) -> String {
        if greeted { return "Welcome back. Ready to continue?" }
        greeted = true
        if askTarget { dialogue.beginTargetSelection() }
        return TrainerGuidance.greeting(session, name: name, askTarget: askTarget)
    }
    var conversationContext: String { String(conversation.suffix(8).joined(separator: "\n").suffix(1800)) }
    func remember(question: String, answer: String) {
        conversation.append("User: " + String(question.prefix(250)))
        conversation.append("Coach: " + String(answer.prefix(350)))
        if conversation.count > 12 { conversation.removeFirst(conversation.count - 12) }
    }
    /// The same dialogue and action path is used by text and speech.
    func routeUserText(_ text: String, autoRest: Bool) -> String? {
        let parsed = CoachCommand.parse(text)
        var updated = session
        var agent = dialogue
        if let answer = agent.respond(text, session: &updated) {
            session = updated; dialogue = agent
            if !clarification.review(answer, pending: dialogue.stage != .idle && dialogue.draft == nil, stage: dialogue.stage) {
                dialogue.cancelPending(); message = "Let’s keep your current workout for now. Tell me what you want to train, or continue when ready."
            } else { message = answer }
            scheduleRest()
            remember(question: text, answer: message); return message
        }
        dialogue = agent
        guard parsed != .question else { return nil }
        let answer = performVoice(parsed, autoRest: autoRest)
        remember(question: text, answer: answer); return answer
    }
    func resolveInterpretation(_ result: CoachInterpretation, question: String) -> String {
        // The model can open a proposal flow, never commit a change.
        let answer: String
        switch result.action {
        case .none:
            if clarification.review(result.reply, pending: dialogue.stage != .idle && dialogue.draft == nil, stage: dialogue.stage) { answer = result.reply }
            else { dialogue.cancelPending(); answer = "Let’s keep the current workout for now. Tell me what you want to train when ready." }
            remember(question: question, answer: answer)
        case .deferCurrent: answer = proposeDefer(); remember(question: question, answer: answer)
        case .findAlternative:
            answer = routeUserText("Find an alternative for this exercise", autoRest: false) ?? "Tell me what equipment is available."
            remember(question: question, answer: answer)
        }
        return answer
    }
    var alternatives: [ExerciseAlternative] { session.current.map { ExerciseAlternatives.alternatives(for: $0) } ?? [] }
    func proposeAlternative(_ option: ExerciseAlternative) -> String {
        message = dialogue.proposeReplacement(option, session: session); return message
    }
    func proposeDefer() -> String { message = dialogue.proposeDefer(session: session); return message }
    func approveAdaptation() -> String {
        var updated = session
        let answer = dialogue.approve(session: &updated)
        session = updated; message = answer; scheduleRest(); return answer
    }
    func rejectAdaptation() -> String { message = dialogue.reject(); return message }

    let restFinished = PassthroughSubject<String, Never>()
    let activityFinished = PassthroughSubject<String, Never>()
    private var activityTask: Task<Void, Never>?
    private var restTask: Task<Void, Never>?
    private var budgetTask: Task<Void, Never>?
    private var announcedBudget: Date?
    private let reminderID = UUID().uuidString
    private let liveRest = RestLiveActivityService()
    private var scheduledReminderDeadline: Date?
    init(plan: WorkoutPlan) { session = WorkoutSession(plan: plan) }
    func reset(to plan: WorkoutPlan) { close(); session = WorkoutSession(plan: plan); message = ""; dialogue = AdaptiveCoach(); dialogue.prefersGentleTraining = preferences.experience == .beginner; conversation = []; greeted = false; announcedBudget = nil; agent.reset(); clarification.reset(); formObservation = nil; formOfferID = nil }
    func start(coachingMode: WorkoutCoachingMode = .manual) { session.start(coachingMode: coachingMode); message = session.currentCue }
    func enableVoiceCoaching() { session.enableVoiceCoaching(); message = session.currentCue }
    @discardableResult func perform(_ command: CoachCommand) -> String {
        dialogue.cancelPending()
        let reply: String
        switch command {
        case .timeBudget(let minutes): reply = session.setTimeBudget(minutes)
        case .timeRemaining:
            if let remaining = session.remainingBudgetMinutes() {
                reply = remaining == 0 ? "Your available training time is up. Finish safely, cool down and save your work when ready." : "You have about \(remaining) minutes left. Leave time to recover and cool down."
            } else { reply = "You haven’t set a time limit yet. Tell me how many minutes you have." }
        case .log(let reps): reply = session.log(reps)
        case .logWeighted(let reps, let kg): reply = session.log(reps, weightKg: kg)
        case .advance: reply = session.advance(markComplete: false)
        case .complete: reply = session.advance(markComplete: true)
        case .current: reply = session.currentCue
        case .rest: reply = session.rest()
        case .restFor(let seconds): reply = session.rest(seconds: seconds)
        case .cancelRest: session.clearRest(); reply = "Rest timer canceled. Continue when ready."
        case .undo: session.undoLastSet(); reply = "Last set removed, if present."
        case .safety: session.clearRest(); session.clearActivity(); reply = "Stop exercising now. If you have chest pain, trouble breathing, fainting or other severe symptoms, call emergency services. Seek medical advice before continuing."
        case .stop: reply = "Voice coach stopped. Your workout remains open. Use Finish and save to keep your results."
        case .remaining: reply = session.remainingCue
        case .form: reply = TrainerGuidance.form(session.current?.name)
        case .easier: reply = TrainerGuidance.easier(session) + (session.current != nil ? " " + session.rest(seconds: 90) : "")
        case .harder: reply = TrainerGuidance.harder(session)
        case .motivation: reply = TrainerGuidance.encouragement(session)
        case .ready: session.clearRest(); reply = session.targetActivitySeconds != nil ? session.startActivity() : TrainerGuidance.ready(session)
        case .startActivity: reply = session.startActivity()
        case .cancelActivity: session.clearActivity(); reply = "Movement timer canceled. Restart when comfortable."
        case .question: reply = "Ask the coach while the call is active, or use the text coach."
        case .unknown: reply = "I didn’t catch a complete workout command. Could you say that again? I haven’t changed your workout."
        }
        message = reply; scheduleRest(); return reply
    }
    /// Called only by the active voice coach after a recognized set is actually recorded.
    func performVoice(_ command: CoachCommand, autoRest: Bool) -> String {
        let current = session.current?.id
        let before = current.map { session.repSets[$0, default: []].count } ?? 0
        let reply = perform(command)
        guard autoRest, let current, session.current?.id == current, let target = session.targetSets,
              session.repSets[current, default: []].count == before + 1, before + 1 < target else { return reply }
        let rest = session.rest()
        message = "Set \(before + 1) recorded. " + rest
        scheduleRest()
        if session.coachingMode == .manual { return message }
        return reply.components(separatedBy: " Say rest for a timer").first.map { $0 + " " + rest } ?? message
    }
    func logManual(reps: Int, weightKg: Double?) { dialogue.cancelPending(); message = session.log(reps, weightKg: weightKg); scheduleRest() }
    func select(_ exercise: Exercise) { dialogue.cancelPending(); session.select(exercise); message = session.currentCue; scheduleRest() }
    func undoLastSet() { dialogue.cancelPending(); session.undoLastSet(); message = "Last set removed, if present."; scheduleRest() }
    func clearRest() { dialogue.cancelPending(); session.clearRest(); scheduleRest() }
    func close() { RestNotificationService.cancel(reminderID); liveRest.end(); scheduledReminderDeadline = nil; agent.reset(); restTask?.cancel(); restTask = nil; activityTask?.cancel(); activityTask = nil; budgetTask?.cancel(); budgetTask = nil }
    private func scheduleRest() {
        if scheduledReminderDeadline != session.restUntil { scheduledReminderDeadline = session.restUntil; RestNotificationService.schedule(reminderID, deadline: session.restUntil); liveRest.schedule(session.restUntil) }
        budgetTask?.cancel(); budgetTask = nil
        if let deadline = session.timeBudgetUntil, announcedBudget != deadline {
            budgetTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow)))
                guard !Task.isCancelled, let self, self.session.timeBudgetUntil == deadline, self.announcedBudget != deadline else { return }
                self.announcedBudget = deadline
                let cue = "Your available training time is up. Don’t rush. Cool down safely and save your recorded work when ready."
                self.message = cue; self.restFinished.send(cue)
            }
        }
        restTask?.cancel(); restTask = nil
        activityTask?.cancel(); activityTask = nil
        if let deadline = session.activityUntil {
            activityTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow)))
                guard !Task.isCancelled, let self, self.session.activityUntil == deadline, let cue = self.session.expireActivity(at: max(Date(), deadline)) else { return }
                self.message = cue; self.activityFinished.send(cue)
            }
        }
        guard let deadline = session.restUntil else { return }
        restTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow)))
            guard !Task.isCancelled, let self, self.session.restUntil == deadline, let cue = self.session.expireRest(at: max(Date(), deadline)) else { return }
            self.liveRest.end(); self.message = cue; self.restFinished.send(cue)
        }
    }
}
