import Foundation
import Testing
@testable import RepVoice

struct RepVoiceTests {
    @MainActor @Test func storageRoundTripAndRemoval() throws {
        let suite = "RepVoiceTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let squat = Exercise(name: "Squat", prescription: "10 reps")
        let plank = Exercise(name: "Plank", prescription: "30 seconds")
        let plan = WorkoutPlan(title: "Strength", subtitle: "Starter", duration: 10, icon: "figure.strengthtraining.traditional", exercises: [squat, plank])
        let store = WorkoutStore(defaults: defaults)
        #expect(store.entries.isEmpty)
        store.log(plan, completed: [squat], minutes: 3)
        let reloaded = WorkoutStore(defaults: defaults)
        let saved = try #require(reloaded.entries.first)
        #expect(reloaded.entries.count == 1)
        #expect(saved.title == "Strength")
        #expect(saved.duration == 3)
        #expect(saved.exercises.map(\.name) == ["Squat"])
        reloaded.remove(saved)
        #expect(WorkoutStore(defaults: defaults).entries.isEmpty)
    }
    
    @MainActor @Test func unreadableHistoryDoesNotCrash() throws {
        let suite = "RepVoiceTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data("invalid".utf8), forKey: "repvoice.workouts.v1")
        #expect(WorkoutStore(defaults: defaults).entries.isEmpty)
    }
}

extension RepVoiceTests {
    @MainActor @Test func voiceCommandParsing() {
        #expect(CoachCommand.parse("Log ten reps!") == .log(10))
        #expect(CoachCommand.parse("Log 10 reps") == .log(10))
        #expect(CoachCommand.parse("Log twenty one reps") == .log(21))
        #expect(CoachCommand.parse("What's next?") == .advance)
        #expect(CoachCommand.parse("Current exercise") == .current)
        #expect(CoachCommand.parse("Log ten sets") == .unknown)
        #expect(CoachCommand.parse("Log -10 reps") == .unknown)
        #expect(CoachCommand.parse("Log 101 reps") == .unknown)
        #expect(CoachCommand.parse("Log ten reps, what is next") == .unknown)
        #expect(CoachCommand.parse("I feel chest pain") == .safety)
        #expect(CoachCommand.parse("stop coach") == .stop)
    }
    @MainActor @Test func nextAdvancesAndKeepsLoggedSets() throws {
        let plan = try #require(WorkoutLibrary.plans.first)
        let model = WorkoutSessionViewModel(plan: plan)
        model.start()
        let first = try #require(model.session.current)
        #expect(model.perform(.log(10)).contains("Recorded 10"))
        #expect(model.perform(.advance).contains(plan.exercises[1].name))
        #expect(model.session.current?.id == plan.exercises[1].id)
        #expect(model.session.repSets[first.id] == [10])
        #expect(!model.session.completed.contains(first.id))
        #expect(model.perform(.current).contains(plan.exercises[1].name))
        #expect(model.perform(.complete).contains(plan.exercises[2].name))
        _ = model.perform(.advance)
        #expect(model.session.current == nil)
        #expect(model.session.canSave)
        #expect(model.session.recordedExercises.first?.loggedSets == [10])
    }
    @MainActor @Test func squatCounterRequiresCompleteVisibleCycle() {
        var counter = SquatCounter()
        for angle in [165.0, 165, 105, 105, 165, 165] { counter.update(kneeAngle: angle) }
        #expect(counter.reps == 1)
        counter.update(kneeAngle: 100); counter.update(kneeAngle: nil)
        counter.update(kneeAngle: 165); counter.update(kneeAngle: 165)
        #expect(counter.reps == 1)
    }
    @MainActor @Test func watchImportDeduplicates() throws {
        let suite = "RepVoiceWatchTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = WorkoutStore(defaults: defaults)
        let item = WatchWorkoutPayload(id: UUID(), startedAt: Date().addingTimeInterval(-120), endedAt: Date(), sets: [10, 8])
        store.importWatch(item); store.importWatch(item)
        #expect(store.entries.count == 1)
        #expect(store.entries.first?.exercises.first?.loggedSets == [10, 8])
    }
    @MainActor @Test func bundledCatalogDecodes() throws {
        let items = try ExerciseCatalogRepository.load()
        #expect(items.count == 708)
        let item = try #require(items.first(where: { $0.id == "90-90-hold" }))
        #expect(!item.instructions_en.isEmpty)
        #expect(item.imagePaths.allSatisfy { ExerciseCatalogRepository.imageURL(path: $0) != nil })
    }
}

extension RepVoiceTests {
    @MainActor @Test func extendedVoiceCommandsAndAutomaticRest() throws {
        #expect(CoachCommand.parse("I finished ten reps") == .log(10))
        #expect(CoachCommand.parse("Log 8 reps at 12.5 kg") == .logWeighted(8, 12.5))
        #expect(CoachCommand.parse("Rest for ninety seconds") == .restFor(90))
        #expect(CoachCommand.parse("Log 1.5 reps") == .unknown)
        let plan = try #require(WorkoutLibrary.plans.first)
        let model = WorkoutSessionViewModel(plan: plan)
        model.start()
        let id = try #require(model.session.current?.id)
        #expect(model.performVoice(.log(10), autoRest: true).contains("Rest for sixty seconds"))
        #expect(model.session.repSets[id] == [10])
        #expect(model.session.restUntil != nil)
        _ = model.performVoice(.log(10), autoRest: true)
        #expect(model.performVoice(.log(10), autoRest: true).contains(plan.exercises[1].name))
        #expect(model.session.restUntil == nil)
        #expect(model.session.current?.id == id)
        _ = model.perform(.advance)
        #expect(model.session.current?.id == plan.exercises[1].id)
        model.close()
    }
    @MainActor @Test func customRestExpiresOnlyOnce() {
        var session = WorkoutSession(plan: WorkoutLibrary.plans[0])
        let now = Date(timeIntervalSince1970: 100)
        session.start(at: now)
        _ = session.rest(at: now, seconds: 90)
        #expect(session.expireRest(at: now.addingTimeInterval(89)) == nil)
        #expect(session.expireRest(at: now.addingTimeInterval(90)) != nil)
        #expect(session.expireRest(at: now.addingTimeInterval(91)) == nil)
    }
}

extension RepVoiceTests {
    @MainActor @Test func customWorkoutPersistenceAndEditing() throws {
        let suite = "RepVoiceCustomTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = CustomWorkoutStore(defaults: defaults)
        var settings = CustomWorkoutSettings(); settings.goal = .muscle; settings.equipment = .dumbbells
        var workout = SavedWorkout.generated(settings)
        #expect(store.save(workout))
        workout.title = "My session"; workout.exercises[0].prescription = "2 sets · 9 reps"
        #expect(store.save(workout))
        let reopened = CustomWorkoutStore(defaults: defaults)
        #expect(reopened.workouts.count == 1)
        #expect(reopened.workouts.first?.title == "My session")
        #expect(reopened.workouts.first?.plan.exercises[0].prescription == "2 sets · 9 reps")
        reopened.remove(workout.id)
        #expect(CustomWorkoutStore(defaults: defaults).workouts.isEmpty)
    }
    @MainActor @Test func homeCoachTrainerState() throws {
        let model = WorkoutSessionViewModel(plan: WorkoutLibrary.plans[0]); model.start()
        #expect(model.perform(.remaining).contains("3 sets left"))
        _ = model.performVoice(.log(10), autoRest: true)
        #expect(model.perform(.remaining).contains("2 sets left"))
        #expect(model.perform(.easier).contains("90 seconds"))
        #expect(model.perform(.form).contains("can’t see"))
        _ = model.perform(.ready)
        #expect(model.session.restUntil == nil)
        _ = model.perform(.advance)
        #expect(model.session.current?.name == WorkoutLibrary.plans[0].exercises[1].name)
        model.reset(to: WorkoutLibrary.plans[1]); #expect(model.session.startedAt == nil)
        model.close()
    }
    @MainActor @Test func agencySelectionAndActivityTimer() {
        #expect(PoliceAgency.all.count == 18)
        #expect(PoliceAgency.resolve("rcmp").assessment == .pfa)
        #expect(PoliceAgency.resolve("rnc").assessment == .rncPFA)
        var settings = CustomWorkoutSettings(); settings.goal = .endurance
        let model = WorkoutSessionViewModel(plan: settings.makePlan()); model.start()
        _ = model.perform(.ready)
        #expect(model.session.activityUntil != nil)
        _ = model.perform(.cancelActivity)
        #expect(model.session.activityUntil == nil)
        _ = model.perform(.complete)
        #expect(model.session.canSave)
        model.close()
    }
}

extension RepVoiceTests {
    @MainActor @Test func plannedPoliceSessionUsesSharedWorkoutHistory() throws {
        let agency = PoliceAgency.resolve("toronto")
        let now = Date()
        let date = try #require(Calendar.current.date(byAdding: .day, value: 56, to: now))
        let week = try #require(PoliceTrainingProgram.weeks(today: now, testDate: date, beginner: true, assessment: agency.assessment).first)
        let plan = try #require(week.sessions[1].workout(agency: agency, week: week.number, session: 2))
        let model = WorkoutSessionViewModel(plan: plan)
        model.start()
        _ = model.perform(.complete)
        _ = model.performVoice(.log(8), autoRest: false)
        #expect(model.session.canSave)
        let suite = "RepVoicePolicePlanTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite); model.close() }
        let store = WorkoutStore(defaults: defaults)
        let started = try #require(model.session.startedAt)
        let entry = try #require(store.log(plan, completed: model.session.recordedExercises, start: started, end: started.addingTimeInterval(120)))
        #expect(entry.title.contains("Toronto Police Service · W1 S2"))
        #expect(WorkoutStore(defaults: defaults).entries.first?.exercises.last?.loggedSets == [8])
    }
}


extension RepVoiceTests {
    @MainActor @Test func manualWorkoutModeAndExplicitVoiceOptIn() throws {
        let plan = try #require(WorkoutLibrary.plans.first)
        let model = WorkoutSessionViewModel(plan: plan)
        model.start(coachingMode: .manual)
        let movement = try #require(model.session.current)
        let start = model.session.startedAt
        #expect(!model.session.coachingMode.showsVoiceControls)
        #expect(model.session.coachingMode.callActionTitle(isActive: false) == "Enable voice coaching")
        #expect(model.performVoice(.log(10), autoRest: true).contains("Set 1 recorded"))
        #expect(model.session.restUntil != nil)
        #expect(model.session.repSets[movement.id] == [10])
        #expect(model.session.coachingMode == .manual)
        let coach = VoiceCoachViewModel()
        coach.stop() // No audio session activation or deactivation in an idle manual workout.
        #expect(!coach.active)
        model.enableVoiceCoaching()
        #expect(model.session.coachingMode.showsVoiceControls)
        #expect(model.session.startedAt == start)
        #expect(model.session.repSets[movement.id] == [10])
        #expect(model.session.coachingMode.callActionTitle(isActive: true) == "End coaching call")
        #expect(model.session.coachingMode.callActionTitle(isActive: false) == "Resume coaching call")
        model.reset(to: plan)
        #expect(model.session.coachingMode == .manual)
        #expect(model.session.startedAt == nil)
    }
    @MainActor @Test func timeBudgetPreservesWorkout() {
        let model = WorkoutSessionViewModel(plan: WorkoutLibrary.plans[0])
        model.start(coachingMode: .voice)
        _ = model.performVoice(.log(10), autoRest: false)
        let before = model.session.repSets
        let cursor = model.session.cursor
        #expect(CoachCommand.parse("I have 20 mins") == .timeBudget(20))
        let response = model.performVoice(.timeBudget(20), autoRest: true)
        #expect(response.contains("20 minutes"))
        #expect(model.session.repSets == before)
        #expect(model.session.cursor == cursor)
        #expect(model.session.remainingBudgetMinutes() == 20)
        model.close()
    }
}

extension RepVoiceTests {
    @MainActor @Test func adaptiveCoachRoutesSharedTextAndVoiceState() throws {
        let model = WorkoutSessionViewModel(plan: WorkoutLibrary.plans[0])
        defer { model.close() }
        model.start(coachingMode: .voice)
        let originalIDs = model.session.plan.exercises.map(\.id)
        #expect(model.routeUserText("I only have 20 minutes today", autoRest: false)?.contains("equipment") == true)
        #expect(model.routeUserText("Just dumbbells, and my legs are sore", autoRest: false)?.contains("upper-body") == true)
        #expect(model.dialogue.draft != nil)
        #expect(model.session.plan.exercises.map(\.id) == originalIDs)
        #expect(model.routeUserText("Sounds good. Let's start", autoRest: false)?.contains("Workout updated") == true)
        #expect(model.session.current?.name == "Gentle shoulder warm-up")
        #expect(model.session.activityUntil != nil)
        #expect(model.dialogue.draft == nil)
        _ = model.perform(.complete)
        #expect(model.session.current?.name == "Dumbbell Shoulder Press")
    }
    @MainActor @Test func adaptiveManualReplacementAndModelSuggestionDoNotEraseSets() throws {
        let plan = WorkoutPlan(title: "Gym", subtitle: "Test", duration: 25, icon: "dumbbell", exercises: [Exercise(name: "Barbell Bench Press", prescription: "3 sets · 8 reps"), Exercise(name: "Barbell Back Squat", prescription: "3 sets · 8 reps")])
        let model = WorkoutSessionViewModel(plan: plan)
        defer { model.close() }
        model.start()
        model.logManual(reps: 8, weightKg: 25)
        let original = try #require(model.session.current)
        let option = try #require(model.alternatives.first { $0.name == "Machine Chest Press" })
        _ = model.proposeAlternative(option)
        #expect(model.session.current?.id == original.id)
        #expect(model.approveAdaptation().contains("Workout updated"))
        #expect(model.session.current?.name == "Machine Chest Press")
        #expect(model.session.recordedExercises.first?.loggedWeightsKg == [25])
        #expect(model.session.coachingMode == .manual)
        let current = model.session.current?.id
        _ = model.resolveInterpretation(.init(reply: "Move it later", action: .deferCurrent), question: "Can we do this later?")
        #expect(model.session.current?.id == current)
        #expect(model.dialogue.draft != nil)
        _ = model.rejectAdaptation()
        #expect(model.dialogue.draft == nil)
    }
}

extension RepVoiceTests {
    @MainActor @Test func rootNavigationProtectsActiveWorkout() {
        var navigation = RepVoiceNavigation()
        #expect(RepVoiceTab.allCases.map(\.title) == ["Home", "Workouts", "Form", "Progress", "Exam Prep"])
        #expect(navigation.selected == .home)
        let model = WorkoutSessionViewModel(plan: WorkoutLibrary.plans[0])
        defer { model.close() }
        model.start(coachingMode: .manual)
        model.logManual(reps: 10, weightKg: 5)
        let sets = model.session.repSets
        let start = model.session.startedAt
        for tab in RepVoiceTab.allCases where tab != .home {
            let allowed = navigation.select(tab, homeWorkoutActive: true)
            #expect(!allowed)
            #expect(navigation.selected == .home)
            #expect(model.session.repSets == sets)
            #expect(model.session.startedAt == start)
        }
        model.reset(to: WorkoutLibrary.plans[0])
        let allowed = navigation.select(.workouts, homeWorkoutActive: false)
        #expect(allowed)
        #expect(navigation.selected == .workouts)
    }
}

extension RepVoiceTests {
    @MainActor @Test func cameraOfferRequiresExplicitConsentAndForeground() async {
        let model = WorkoutSessionViewModel(plan: WorkoutLibrary.plans[0]); model.start(coachingMode: .voice)
        defer { model.close() }
        let baseline = model.formStartRequest
        _ = await model.handleUserText("start camera", autoRest: false)
        #expect(model.formStartRequest == baseline)
        let offer = await model.handleUserText("check my form", autoRest: false)
        #expect(offer.contains("start camera"))
        #expect(model.formStartRequest == baseline)
        _ = await model.handleUserText("start camera", autoRest: false)
        #expect(model.formStartRequest == baseline + 1)
        let stops = model.formStopRequest
        _ = await model.handleUserText("My chest hurts", autoRest: false)
        #expect(model.formStopRequest == stops + 1)
        model.cameraInForeground = false
        let locked = await model.handleUserText("check my form", autoRest: false)
        #expect(locked.contains("Unlock"))
        #expect(model.formStartRequest == baseline + 1)
    }
    @MainActor @Test func validatedModelActionOnlyProposes() {
        let model = WorkoutSessionViewModel(plan: WorkoutLibrary.plans[0]); model.start()
        defer { model.close() }
        let current = model.session.current?.id
        let answer = model.resolveInterpretation(.init(reply: "Move later?", action: .deferCurrent), question: "Can we do this later?")
        #expect(!answer.isEmpty)
        #expect(model.dialogue.draft != nil)
        #expect(model.session.current?.id == current)
        _ = model.rejectAdaptation()
        #expect(model.session.current?.id == current)
    }
    @MainActor @Test func multiMovementWatchImportsActualWeightsOnce() throws {
        let suite = "RepVoiceMultiWatchTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let start = Date().addingTimeInterval(-120)
        var draft = WatchSessionDraft(id: UUID(), startedAt: start, selection: "Squat")
        #expect(draft.log(10, kg: nil, at: start.addingTimeInterval(10)))
        draft.select("Curl")
        #expect(draft.log(8, kg: 5, at: start.addingTimeInterval(30)))
        let payload = try #require(draft.payload(end: Date()))
        let store = WorkoutStore(defaults: defaults)
        #expect(store.importWatch(payload) != nil)
        #expect(store.importWatch(payload) == nil)
        #expect(store.entries.count == 1)
        #expect(store.entries.first?.exercises.map(\.name) == ["Squat", "Curl"])
        #expect(store.entries.first?.exercises.last?.loggedWeightsKg == [5])
    }
    @MainActor @Test func historyBasedCoachingUsesSavedSets() {
        let exercise = Exercise(name: "Bodyweight squat", prescription: "3 sets · 10 reps", loggedSets: [10], loggedWeightsKg: [nil])
        let item = WorkoutEntry(title: "Actual workout", duration: 10, date: Date(), exercises: [exercise])
        #expect(TrainingInsights.exposure(entries: [item]).map(\.muscle).contains("Quadriceps"))
        #expect(TrainingInsights.progression(for: exercise.name, entries: [item]) == nil)
        #expect(TrainingInsights.summary(title: item.title, exercises: item.exercises).contains("10 logged reps"))
    }
}
