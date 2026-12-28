import Foundation

/// Contextual, bounded local coach guidance. Does not assert camera observation or prescribe loads.
enum TrainerGuidance {
    static func preferredName(_ value: String) -> String {
        String(value.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ").prefix(40))
    }
    static func greeting(_ session: WorkoutSession, name: String = "", askTarget: Bool = false) -> String {
        let name = preferredName(name)
        let hello = name.isEmpty ? "Hello!" : "Hello, \(name)!"
        if session.cursor > 0 || !session.repSets.isEmpty || !session.completed.isEmpty || session.activityUntil != nil || session.restUntil != nil {
            return "Welcome back. \(session.current?.name ?? "Workout complete"). Ready to continue?"
        }
        return askTarget ? "\(hello) What’s your target muscle today?" : "\(hello) Ready for \(session.plan.title)?"
    }
    static func timeLimited(_ session: WorkoutSession, minutes: Int) -> String {
        guard let current = session.current else { return "You have \(minutes) minutes. Your plan is finished; save your work and cool down comfortably." }
        if minutes <= 5 { return "We have \(minutes) minutes. Don’t rush. Finish your current effort safely, cool down and save what you’ve done. Your recorded sets are safe in this session." }
        let next = session.nextMovement.map { "If time allows, do \($0.name) next." } ?? "Then cool down."
        let currentAdvice: String
        if let seconds = session.targetActivitySeconds {
            currentAdvice = seconds > max(0, minutes - 3) * 60 ? "The full timer for \(current.name) may not fit. Choose a shorter comfortable effort or skip it; don’t rush." : "Start with \(current.name) at an easy pace; stop its timer early if needed."
        } else if let target = session.targetSets {
            let remaining = max(0, target - session.repSets[current.id, default: []].count)
            currentAdvice = remaining == 0 ? "Your planned sets for \(current.name) are already logged. Move on when ready." : "Focus on \(min(2, remaining)) controlled \(remaining == 1 ? "set" : "sets") of \(current.name), resting as needed."
        } else { currentAdvice = "Focus on a comfortable effort of \(current.name), resting as needed." }
        return "We have \(minutes) minutes. Let’s make them count without rushing. \(currentAdvice) \(next) Leave a few minutes to cool down. I’ll keep your current plan and logged work; skip other movements or finish when you’re ready."
    }
    static func basicAnswer(_ question: String, exercise: String?) -> String {
        let q = question.lowercased()
        if ["form", "technique", "how do i", "how should i perform"].contains(where: q.contains) { return form(exercise) }
        if ["hello", "hi", "hey", "thanks", "thank you"].contains(q.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))) { return "I’m here to help. Tell me how much time you have, how the current exercise feels, or ask for a technique tip." }
        if ["weight loss", "lose weight", "stronger", "build muscle", "endurance"].contains(where: q.contains) { return "We can tailor training to that goal. For today, work at a comfortable pace and keep recovery time. For a different program, choose a custom workout for your goal after saving this session." }
        return "I’m using basic offline coaching, so I can’t answer that freely. Tell me your available workout time or how the current movement feels, or ask for an exercise tip."
    }
    static func form(_ name: String?) -> String {
        guard let name else { return "There’s no current movement. Choose a workout first." }
        let n = name.lowercased()
        let tip: String
        if n.contains("squat") { tip = "Keep your feet stable, sit down under control, and let your knees track comfortably in the direction of your toes." }
        else if n.contains("push-up") || n.contains("bench press") { tip = "Keep your torso stable, lower under control and use a comfortable range of motion." }
        else if n.contains("row") { tip = "Keep your torso steady, draw your elbow back smoothly, and avoid jerking the load." }
        else if n.contains("bridge") || n.contains("deadlift") || n.contains("hinge") { tip = "Move from your hips with a stable torso and a comfortable range. Avoid forcing the movement." }
        else if n.contains("walk") || n.contains("jog") || n.contains("march") { tip = "Keep a comfortable stride and a pace at which you can still talk." }
        else { tip = "Move slowly and under control, breathe naturally and use the exercise library for the specific technique." }
        return "For \(name): \(tip) I can’t see your form in this voice session."
    }
    static func easier(_ session: WorkoutSession) -> String {
        "No need to push through fatigue. Take a break, reduce the load or range, or skip this movement. \(session.remainingCue) Tell me when you’re ready."
    }
    static func harder(_ session: WorkoutSession) -> String {
        if session.targetActivitySeconds != nil { return "Good work. Keep the movement comfortable; don’t rush or increase intensity just because it feels easy. " + session.currentCue }
        return "Nice work. If that set was comfortable and controlled, you can try the smallest available increase next set, or keep the same load and slow the reps. Never increase if form or comfort suffers. \(session.remainingCue)"
    }
    static func encouragement(_ session: WorkoutSession) -> String {
        let sets = session.repSets.values.reduce(0) { $0 + $1.count }
        return sets > 0 ? "You’ve recorded \(sets) \(sets == 1 ? "set" : "sets") so far. Focus on one controlled set at a time. \(session.remainingCue)" : "Start at a comfortable pace. Consistency matters more than pushing hard today. \(session.remainingCue)"
    }
    static func ready(_ session: WorkoutSession) -> String {
        guard let current = session.current else { return session.currentCue }
        if let target = session.targetSets, session.repSets[current.id, default: []].count >= target {
            return session.nextMovement.map { "Your planned sets are logged. Next is \($0.name). Say what’s next to advance." } ?? "Your planned sets are logged. Say exercise complete, then save your workout."
        }
        return "When you’re comfortable, begin your next set of \(current.name). \(session.remainingCue)"
    }
}
