// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import UserNotifications

/// When the notification primer shows: once, at the first successful remote start, while iOS
/// has never asked. Turn On Notifications then lets iOS ask; Not Now leaves iOS unasked, and
/// Settings › Notifications still offers Allow.
enum NotificationPrimer {
    static let shownKey = "notifications.primer.shown"

    /// Whether the primer shows: never shown before, and iOS hasn't asked yet.
    static func isDue(defaults: UserDefaults = .standard, iOSHasAsked: Bool) -> Bool {
        !defaults.bool(forKey: shownKey) && !iOSHasAsked
    }

    /// Whether the primer shows now, from iOS's own record of whether it has asked.
    static func isDue(defaults: UserDefaults = .standard) async -> Bool {
        guard !defaults.bool(forKey: shownKey) else { return false }
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return isDue(defaults: defaults, iOSHasAsked: status != .notDetermined)
    }

    static func markShown(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: shownKey)
    }
}
