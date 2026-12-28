#if os(iOS) && canImport(ActivityKit)
import Foundation
import ActivityKit

/// No name, workout history, health readings or camera data on the Lock Screen.
nonisolated struct RestActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let start: Date
        let deadline: Date
    }
}
#endif
