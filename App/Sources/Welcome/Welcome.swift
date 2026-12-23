// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import TipKit

/// Whether the welcome has been closed, however it was closed; the tour's tips wait for it.
/// Kept in UserDefaults, so resetting tips doesn't bring the welcome back, and mirrored into
/// a TipKit parameter for the tips' rules.
enum Welcome {
    static let seenKey = "forge.welcome.seen"

    @Parameter(.transient) static var seen: Bool = false

    static var hasBeenSeen: Bool {
        get { UserDefaults.standard.bool(forKey: seenKey) }
        set {
            UserDefaults.standard.set(newValue, forKey: seenKey)
            seen = newValue
        }
    }
}
