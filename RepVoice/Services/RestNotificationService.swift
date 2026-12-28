import Foundation
import UserNotifications

@MainActor enum RestNotificationService {
    static func request() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }
    static func cancel(_ id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["repvoice.rest." + id])
    }
    static func schedule(_ id: String, deadline: Date?) {
        cancel(id)
        guard UserDefaults.standard.bool(forKey: "repvoice.rest.notifications"), let deadline, deadline > Date() else { return }
        let content = UNMutableNotificationContent()
        content.title = "Rest timer finished"
        content.body = "Continue when comfortable."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, deadline.timeIntervalSinceNow), repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "repvoice.rest." + id, content: content, trigger: trigger)) { _ in }
    }
}
