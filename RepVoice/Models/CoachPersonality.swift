import Foundation

enum CoachPersonality: String, CaseIterable, Identifiable {
    case supportive = "Supportive", energetic = "Energetic", calm = "Calm"
    var id: String { rawValue }
    var instruction: String {
        switch self {
        case .supportive: return "Friendly, specific, encouraging and concise."
        case .energetic: return "Upbeat and lively, but never pressure the user or exaggerate achievements."
        case .calm: return "Patient, steady, low-pressure and concise."
        }
    }
    var greeting: String {
        switch self { case .supportive: return "I’m here with you. "; case .energetic: return "Let’s make today count! "; case .calm: return "Take your time. " }
    }
    static func resolve(_ raw: String?) -> Self { raw.flatMap(Self.init(rawValue:)) ?? .supportive }
}

/// Model suggestions are untrusted. Only non-mutating proposal flows are permitted.
struct CoachInterpretation: Decodable {
    enum Action: String, Decodable { case none, findAlternative = "find_alternative", deferCurrent = "defer_current" }
    let reply: String
    let action: Action
    var planningRequest: String? = nil
    static func validated(reply: String, action: String, planningRequest: String?) -> Self? {
        let clean = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, clean.count <= 600, let action = Action(rawValue: action), (planningRequest?.count ?? 0) <= 120 else { return nil }
        return .init(reply: clean, action: action, planningRequest: planningRequest)
    }
    static func decode(_ value: String) -> Self? {
        guard value.utf8.count <= 4096, let data = value.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(Self.self, from: data) else { return nil }
        return validated(reply: decoded.reply, action: decoded.action.rawValue, planningRequest: decoded.planningRequest)
    }
}
