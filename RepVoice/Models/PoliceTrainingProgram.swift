import Foundation

/// A conditioning session with executable prescriptions, not an official test simulation.
struct PoliceTrainingSession: Equatable {
    struct Movement: Equatable {
        let name: String
        let prescription: String
        var exercise: Exercise { Exercise(name: name, prescription: prescription) }
    }
    let title: String
    let summary: String
    let minutes: Int
    let movements: [Movement]
    let kind: WorkoutActivityKind
    var isRecoveryDay: Bool { movements.isEmpty }

    func workout(agency: PoliceAgency, week: Int, session: Int) -> WorkoutPlan? {
        guard !isRecoveryDay else { return nil }
        return WorkoutPlan(title: "\(agency.name) · W\(week) S\(session) · \(title)",
                           subtitle: "\(agency.assessment.rawValue) conditioning · \(summary)",
                           duration: minutes, icon: "figure.run", exercises: movements.map(\.exercise), activityKind: kind)
    }
}

/// General conditioning, not an official course simulation or readiness score.
struct PoliceTrainingWeek: Identifiable, Equatable {
    let number: Int
    let starts: Date
    let ends: Date
    let phase: String
    let sessions: [PoliceTrainingSession]
    var id: Int { number }
}

enum PoliceTrainingProgram {
    private typealias Move = PoliceTrainingSession.Movement
    private static func move(_ name: String, _ prescription: String) -> Move { Move(name: name, prescription: prescription) }
    private static func walk(_ minutes: Int) -> Move { move("Easy walk", "\(minutes) minutes, conversational pace") }
    private static func warmup() -> Move { walk(3) }
    private static func cooldown() -> Move { walk(3) }
    private static func strength(base: Bool) -> PoliceTrainingSession {
        let sets = base ? 2 : 3
        return .init(title: "Strength & carry", summary: "Comfortable squat, push, pull and carry work. Use only a load you can control.", minutes: base ? 20 : 30,
                     movements: [warmup(), move("Bodyweight squat", "\(sets) sets · 8 reps"), move("Incline push-up", "\(sets) sets · 6 reps"), move("Resistance-band row", "\(sets) sets · 8 reps"), move("Light farmer carry", "30 seconds, comfortable load"), cooldown()], kind: .mixed)
    }
    private static func aerobic(base: Bool) -> PoliceTrainingSession {
        .init(title: "Aerobic endurance", summary: "Keep a conversational pace; walking is always an option.", minutes: base ? 16 : 26,
              movements: [warmup(), move("Brisk walk / easy jog", "\(base ? 10 : 20) minutes, comfortable pace"), cooldown()], kind: .cardio)
    }
    private static func assessmentSession(_ assessment: PoliceAgency.Assessment, base: Bool) -> PoliceTrainingSession {
        let aerobicMinutes = base ? 6 : 10
        let easyAerobic = move("Brisk walk / easy jog", "\(aerobicMinutes) minutes, comfortable pace")
        let title: String
        let summary: String
        let drills: [Move]
        switch assessment {
        case .popat, .pare:
            title = "Agility & aerobic conditioning"
            summary = "Controlled lateral movement and easy aerobic work. Practice official obstacles only with supervision."
            drills = [easyAerobic, move("Side steps", "45 seconds, controlled pace"), move("Light farmer carry", "30 seconds, comfortable load")]
        case .aprep, .prep:
            title = "Shuttle pacing & direction changes"
            summary = "Practice gradual turns at a comfortable pace, not a maximal shuttle test."
            drills = [easyAerobic, move("Easy walk / jog intervals", "4 minutes, gradual changes of direction"), move("Step-ups", "2 sets · 6 reps per side, low step")]
        case .pfa, .rncPFA:
            title = "Lifting, carrying & aerobic intervals"
            summary = "Light loads and safe technique. This is not an official loaded test."
            drills = [easyAerobic, move("Light hip hinge", "2 sets · 8 reps, controlled technique"), move("Light farmer carry", "30 seconds, comfortable load")]
        case .lefa:
            title = "Step-ups, carries & agility"
            summary = "Easy step-ups and controlled carries; practice official stations under supervision."
            drills = [easyAerobic, move("Step-ups", "2 sets · 6 reps per side, low step"), move("Light farmer carry", "30 seconds, comfortable load"), move("Side steps", "45 seconds, controlled pace")]
        case .esap:
            title = "Balance, mobility & endurance"
            summary = "Use support for balance and confirm the official assessment with recruiting."
            drills = [easyAerobic, move("Supported single-leg balance — left", "20 seconds, comfortable"), move("Supported single-leg balance — right", "20 seconds, comfortable"), move("Easy walk", "4 minutes, comfortable pace")]
        }
        return .init(title: title, summary: summary, minutes: base ? 16 : 22, movements: [warmup()] + drills + [cooldown()], kind: .mixed)
    }
    private static var recovery: [PoliceTrainingSession] {
        [
            .init(title: "Easy walk & mobility", summary: "Keep it gentle and take extra rest as needed.", minutes: 12, movements: [walk(8), move("Gentle shoulder circles", "60 seconds, pain-free range"), move("Ankle mobility", "60 seconds, comfortable range"), walk(2)], kind: .mobility),
            .init(title: "Optional light technique", summary: "Optional easy practice only; no maximum-effort trials.", minutes: 10, movements: [walk(5), move("Bodyweight squat", "1 set · 6 reps"), move("Incline push-up", "1 set · 5 reps"), walk(2)], kind: .mixed),
            .init(title: "Rest before assessment", summary: "Rest before the assessment and follow your recruiter’s instructions.", minutes: 0, movements: [], kind: .mixed)
        ]
    }

    static func weeks(today: Date, testDate: Date, beginner: Bool, assessment: PoliceAgency.Assessment = .popat, calendar: Calendar = .current) -> [PoliceTrainingWeek] {
        let start = calendar.startOfDay(for: today)
        let end = calendar.startOfDay(for: testDate)
        guard let days = calendar.dateComponents([.day], from: start, to: end).day, days > 0 else { return [] }
        // Show a rolling 12-week window, never fabricate dates beyond the selected test.
        let count = min(12, (days + 6) / 7)
        return (0..<count).compactMap { index in
            guard let first = calendar.date(byAdding: .day, value: index * 7, to: start),
                  let seventh = calendar.date(byAdding: .day, value: 6, to: first),
                  let lastTrainingDay = calendar.date(byAdding: .day, value: -1, to: end) else { return nil }
            let last = min(seventh, lastTrainingDay)
            let remaining = calendar.dateComponents([.day], from: last, to: end).day ?? 0
            let availableDays = (calendar.dateComponents([.day], from: first, to: last).day ?? 0) + 1
            let taper = remaining <= 7
            let base = beginner || index < 2
            let phase = taper ? "Recovery / taper" : (base ? "Build a base" : "Build consistency")
            let sessionCount = min(3, max(1, (availableDays + 1) / 2))
            // Keep the rest recommendation even in the shortest taper weeks.
            let sessions = taper
                ? Array(recovery.prefix(sessionCount - 1)) + [recovery[2]]
                : Array([aerobic(base: base), strength(base: base), assessmentSession(assessment, base: base)].prefix(sessionCount))
            return PoliceTrainingWeek(number: index + 1, starts: first, ends: last, phase: phase, sessions: sessions)
        }
    }
}
