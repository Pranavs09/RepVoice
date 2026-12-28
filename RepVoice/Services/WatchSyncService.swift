import Foundation
import Combine
import WatchConnectivity

@MainActor final class WatchSyncService: NSObject, ObservableObject, WCSessionDelegate {
    private weak var store: WorkoutStore?
    private var enabled = false
    var onImported: ((WorkoutEntry) -> Void)?
    func connect(store: WorkoutStore, enabled: Bool) {
        self.store = store; self.enabled = enabled
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }
    func setEnabled(_ enabled: Bool) { self.enabled = enabled; publish() }
    func publish() {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated, WCSession.default.isPaired, WCSession.default.isWatchAppInstalled else { return }
        let entries = enabled ? (store?.entries ?? []) : []
        try? WCSession.default.updateApplicationContext(["enabled": enabled, "sessions": entries.count, "minutes": entries.reduce(0) { $0 + $1.duration }])
    }
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) { Task { @MainActor [weak self] in self?.publish() } }
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String : Any] = [:]) {
        guard let data = userInfo["repvoiceWorkout"] as? Data, data.count <= 16384 else { return }
        Task { @MainActor [weak self] in
            guard let self, self.enabled, let payload = try? JSONDecoder().decode(WatchWorkoutPayload.self, from: data), payload.valid else { return }
            if let entry = self.store?.importWatch(payload) { self.onImported?(entry) }; self.publish()
        }
    }
}
