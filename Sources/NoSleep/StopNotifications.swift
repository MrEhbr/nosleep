import NoSleepCore
import Observation
import UserNotifications

@MainActor
@Observable
final class StopNotifications: NSObject, UNUserNotificationCenterDelegate {
    private(set) var notice: String?
    private let preferences: Preferences
    @ObservationIgnored private var isWanted = false

    init(preferences: Preferences) {
        self.preferences = preferences
    }

    func setEnabled(_ enabled: Bool) {
        isWanted = enabled
        guard enabled else {
            preferences.notifiesWhenStopped = false
            notice = nil
            return
        }
        Task {
            let isAllowed = try? await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound])
            guard isWanted else { return }
            preferences.notifiesWhenStopped = isAllowed == true
            notice = isAllowed == true ? nil : Self.deniedNotice
        }
    }

    func refresh() {
        guard preferences.notifiesWhenStopped else { return }
        Task {
            let status = await UNUserNotificationCenter.current().notificationSettings()
                .authorizationStatus
            if status == .notDetermined { preferences.notifiesWhenStopped = false }
            notice = status == .denied ? Self.deniedNotice : nil
        }
    }

    func sendStopped(_ reason: StopReason) {
        guard preferences.notifiesWhenStopped else { return }
        let content = UNMutableNotificationContent()
        content.title = "Your Mac can sleep again"
        content.body = reason.message
        content.sound = .default
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let request = UNNotificationRequest(
            identifier: "stopped", content: content, trigger: nil)
        center.add(request) { error in
            guard error != nil else { return }
            Task { @MainActor in self.notice = "Couldn't show the last notification" }
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    private static let deniedNotice = "Allow NoSleep in System Settings > Notifications"
}
