import Foundation
import ActivityKit

@MainActor final class RestLiveActivityService {
    private var activity: Activity<RestActivityAttributes>?
    private static var cleanedOnLaunch = false
    static var available: Bool {
        (Bundle.main.object(forInfoDictionaryKey: "NSSupportsLiveActivities") as? Bool ?? false) && ActivityAuthorizationInfo().areActivitiesEnabled
    }
    static func clearOrphansAtLaunch() {
        guard available, !cleanedOnLaunch else { return }
        cleanedOnLaunch = true
        // A phone workout is not restored after process termination. Remove its
        // old countdown instead of suggesting a session is still running.
        let orphaned = Activity<RestActivityAttributes>.activities
        Task { for item in orphaned { await item.end(nil, dismissalPolicy: .immediate) } }
    }
    func schedule(_ deadline: Date?) {
        end()
        guard Self.available, UserDefaults.standard.bool(forKey: "repvoice.rest.liveActivity"), let deadline, deadline > Date() else { return }
        do {
            activity = try Activity.request(attributes: RestActivityAttributes(), content: ActivityContent(state: .init(start: Date(), deadline: deadline), staleDate: deadline), pushType: nil)
        } catch { /* The regular timer and optional local notification still work. */ }
    }
    func end() {
        guard let previous = activity else { return }; activity = nil
        Task { await previous.end(nil, dismissalPolicy: .immediate) }
    }
}
