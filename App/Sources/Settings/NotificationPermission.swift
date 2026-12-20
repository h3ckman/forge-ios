// SPDX-License-Identifier: AGPL-3.0-only
import UserNotifications

/// iOS's notification permission, as Settings › Notifications reads and asks for it. `system`
/// asks iOS; a snapshot test passes a fixed answer, so its picture never waits on iOS.
struct NotificationPermission {
    /// iOS's current answer.
    var status: @MainActor () async -> UNAuthorizationStatus
    /// Asks iOS, which shows its prompt the first time.
    var request: @MainActor () async -> Void

    static var system: NotificationPermission {
        NotificationPermission {
            await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        } request: {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        }
    }
}
