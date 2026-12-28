import Foundation
import HealthKit

@MainActor enum HealthExportService {
    private static let store = HKHealthStore()
    static func authorize() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { throw ExportError.unavailable }
        let type = HKObjectType.workoutType()
        do { try await store.requestAuthorization(toShare: [type], read: []) }
        catch { throw ExportError.permission }
        guard store.authorizationStatus(for: type) == .sharingAuthorized else { throw ExportError.permission }
    }
    static func export(_ entry: WorkoutEntry) async throws {
        guard entry.healthExported != true, let start = entry.startedAt, let end = entry.endedAt, end > start, end.timeIntervalSince(start) <= 24 * 3600 else { throw ExportError.invalid }
        try await authorize()
        let configuration = HKWorkoutConfiguration()
        switch entry.activityKind {
        case .cardio, .mixed: configuration.activityType = .mixedCardio
        case .mobility: configuration.activityType = .flexibility
        case .strength: configuration.activityType = .functionalStrengthTraining
        case nil: configuration.activityType = entry.title == "Quick cardio" ? .mixedCardio : (entry.title == "Core & mobility" ? .flexibility : .functionalStrengthTraining)
        }
        configuration.locationType = .unknown
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: nil)
        do {
            try await builder.beginCollection(at: start)
            try await builder.addMetadata([HKMetadataKeySyncIdentifier: "repvoice.\(entry.id.uuidString)", HKMetadataKeySyncVersion: 1])
            try await builder.endCollection(at: end)
            _ = try await builder.finishWorkout()
        } catch { builder.discardWorkout(); throw error }
    }
    enum ExportError: LocalizedError {
        case unavailable, permission, invalid
        var errorDescription: String? {
            switch self {
            case .unavailable: return "Apple Health is unavailable on this device."
            case .permission: return "Apple Health access unavailable or denied. Enable HealthKit in Xcode and allow workout sharing in Health settings."
            case .invalid: return "This session is already exported or has no recorded start and end time."
            }
        }
    }
}
