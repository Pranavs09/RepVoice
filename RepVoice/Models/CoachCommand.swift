import Foundation

enum CoachCommand: Equatable {
    case timeBudget(Int), timeRemaining, log(Int), logWeighted(Int, Double), advance, current, complete, rest, restFor(Int), cancelRest, undo, stop, safety, remaining, easier, harder, form, motivation, ready, startActivity, cancelActivity, question, unknown

    private static let words = ["one":1,"two":2,"three":3,"four":4,"five":5,"six":6,"seven":7,"eight":8,"nine":9,"ten":10,"eleven":11,"twelve":12,"thirteen":13,"fourteen":14,"fifteen":15,"sixteen":16,"seventeen":17,"eighteen":18,"nineteen":19,"twenty":20,"thirty":30,"forty":40,"fifty":50,"sixty":60,"seventy":70,"eighty":80,"ninety":90]
    private static func number(_ tokens: [String]) -> Int? {
        if tokens.count == 1 { return Int(tokens[0]) ?? words[tokens[0]] }
        if tokens.count == 2, let tens = words[tokens[0]], tens >= 20, tens % 10 == 0, let ones = words[tokens[1]], ones < 10 { return tens + ones }
        if tokens == ["one", "hundred"] { return 100 }
        return nil
    }
    private static func workoutMinutes(_ phrase: String) -> Int? {
        let patterns = [
            #"^(?:i (?:only )?(?:have|got)|i ve (?:only )?got|i ve (?:only )?have|i have only|i have just|i only have|we (?:only )?have|i ve only got) (?:only |about |just )?([a-z0-9]+(?: [a-z]+)?) (?:mins?|minutes?)(?: (?:left|today|to work out|to workout|to train|for (?:my |this |a )?workout))?$"#,
            #"^(?:can (?:we|i|you)|let s) (?:do|make|fit in) (?:a )?([a-z0-9]+(?: [a-z]+)?) (?:mins?|minutes?)(?: workout| session)?$"#,
            #"^(?:only |about )?([a-z0-9]+(?: [a-z]+)?) (?:mins?|minutes?)(?: left| today| for training| for my workout)?$"#
        ]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern), let match = regex.firstMatch(in: phrase, range: NSRange(phrase.startIndex..., in: phrase)), let range = Range(match.range(at: 1), in: phrase), let n = number(phrase[range].split(separator: " ").map(String.init)), (1...180).contains(n) else { continue }
            return n
        }
        return nil
    }
    static func parse(_ input: String) -> Self {
        let cleaned = input.lowercased().replacingOccurrences(of: "’", with: "'")
        var tokens = cleaned.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
        if tokens.last == "please" { tokens.removeLast() }
        let phrase = tokens.joined(separator: " ")
        if ["pain", "hurts", "injured", "dizzy", "dizziness", "faint", "fainting", "swollen", "numbness"].contains(where: { tokens.contains($0) }) || ["can t breathe", "cannot breathe", "shortness of breath", "trouble breathing", "feel unwell"].contains(where: { phrase.contains($0) }) { return .safety }
        if ["stop", "stop coach", "stop listening", "end call", "end session", "finish workout", "finish my workout"].contains(phrase) { return .stop }
        if ["what s next", "whats next", "what is next", "next", "next exercise", "next movement", "next workout", "move on", "let s move on to the next workout", "let s move on", "let s move on to the next exercise", "move on to the next exercise", "move on to the next workout", "skip exercise", "go to the next exercise"].contains(phrase) { return .advance }
        if ["movement complete", "exercise complete", "done with exercise", "complete movement", "i m done with this exercise", "i finished this exercise"].contains(phrase) { return .complete }
        if ["current exercise", "repeat", "repeat instructions", "what am i doing", "current movement", "what exercise am i doing"].contains(phrase) { return .current }
        if ["rest", "start rest", "start rest timer", "rest timer"].contains(phrase) { return .rest }
        if ["cancel rest", "skip rest", "stop timer", "cancel timer"].contains(phrase) { return .cancelRest }
        if ["undo last set", "undo set", "remove last set"].contains(phrase) { return .undo }
        if ["how many sets left", "how many sets are left", "how many sets do i have left", "how many reps", "how many reps should i do", "what is my target", "how much is left", "how am i doing", "my progress"].contains(phrase) { return .remaining }
        if ["too hard", "that was too hard", "too heavy", "this is too hard", "this weight is too heavy", "i m tired", "i am tired", "i need a break", "make it easier", "i feel tired", "i m struggling", "i am struggling"].contains(phrase) { return .easier }
        if ["too easy", "that was too easy", "that felt too easy", "this is too easy", "this weight is too light", "make it harder", "can i go heavier"].contains(phrase) { return .harder }
        if ["form", "check my form", "give me a form tip", "give me a technique tip", "how do i do this", "how do i perform this", "how should i do this", "show me how"].contains(phrase) { return .form }
        if ["motivate me", "encourage me", "i need motivation", "i can do this"].contains(phrase) { return .motivation }
        if ["ready", "i m ready", "i am ready", "ready for the next set", "let s go", "continue"].contains(phrase) { return .ready }
        if ["start movement timer", "start activity timer", "start exercise timer", "start cardio timer"].contains(phrase) { return .startActivity }
        if ["cancel activity timer", "cancel movement timer", "stop exercise timer"].contains(phrase) { return .cancelActivity }
        // Reject signs and decimal reps; only the explicitly matched load may be fractional.
        if cleaned.range(of: #"[+-]\s*\d"#, options: .regularExpression) != nil { return .unknown }
        let weighted = #"^(?:log|record|i (?:did|finished|completed))\s+(.+?)\s+reps?\s+(?:at|with)\s+([0-9]+(?:\.[0-9]+)?)\s*(kg|kilograms?|lb|lbs|pounds?)\s*(?:please)?[.!?]?$"#
        let trimmed = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        if let regex = try? NSRegularExpression(pattern: weighted), let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)) {
            func group(_ index: Int) -> String { Range(match.range(at: index), in: trimmed).map { String(trimmed[$0]) } ?? "" }
            guard let reps = number(group(1).components(separatedBy: .whitespaces).filter { !$0.isEmpty }), let load = Double(group(2)) else { return .unknown }
            let unit = group(3)
            let kg = unit == "kg" || unit.hasPrefix("kilogram") ? load : load * 0.45359237
            if (1...100).contains(reps), (0...500).contains(kg), kg.isFinite { return .logWeighted(reps, kg) }
            return .unknown
        }
        // Time available for the workout is not a rest command or a set log.
        if ["how much time do i have left", "how much time is left", "how much time left", "how many minutes left", "how long do i have left", "time remaining"].contains(phrase) { return .timeRemaining }
        if let minutes = workoutMinutes(phrase) { return .timeBudget(minutes) }
        var restTokens = tokens
        if restTokens.first == "start" { restTokens.removeFirst() }
        if restTokens.first == "rest" {
            restTokens.removeFirst()
            if restTokens.first == "for" { restTokens.removeFirst() }
            if let unit = restTokens.last, ["second", "seconds", "minute", "minutes"].contains(unit), let n = number(Array(restTokens.dropLast())), (1...300).contains(n) {
                let seconds = n * (unit.hasPrefix("minute") ? 60 : 1)
                if (15...300).contains(seconds) { return .restFor(seconds) }
            }
        }
        if tokens.first == "log" || tokens.first == "record" { tokens.removeFirst() }
        else if tokens.count >= 2 && tokens[0] == "i" && ["did", "finished", "completed"].contains(tokens[1]) { tokens.removeFirst(2) }
        else if ["rest", "start", "cancel", "undo", "stop", "finish"].contains(tokens.first ?? "") { return .unknown }
        else { return tokens.isEmpty ? .unknown : .question }
        if let unit = tokens.last, ["rep", "reps"].contains(unit), let n = number(Array(tokens.dropLast())), (1...100).contains(n) { return .log(n) }
        return .unknown
    }
}
