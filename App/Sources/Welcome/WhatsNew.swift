// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// When What's New shows: once after an update, never on a first install, where the welcome
/// shows instead. It remembers the last version it was shown for, or the version the welcome
/// was closed on, in `whatsNew.lastVersion`.
enum WhatsNew {
    static let lastVersionKey = "whatsNew.lastVersion"

    /// The version this build calls itself: "1.2".
    static var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    /// Whether this launch shows What's New: the welcome has been closed (so it isn't a first
    /// install) and the sheet hasn't been shown for this version.
    static func isDue(defaults: UserDefaults = .standard, version: String = currentVersion,
                      welcomeSeen: Bool = Welcome.hasBeenSeen) -> Bool {
        guard welcomeSeen, !version.isEmpty else { return false }
        return defaults.string(forKey: lastVersionKey) != version
    }

    /// Remembers that this version needs no What's New: it was shown, or the welcome was.
    static func markShown(defaults: UserDefaults = .standard, version: String = currentVersion) {
        defaults.set(version, forKey: lastVersionKey)
    }
}
