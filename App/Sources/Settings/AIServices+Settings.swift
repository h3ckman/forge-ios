// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

extension AIServices {
    /// Settings › AI › Advanced's switch: Claude with the person's key, or back to Automatic.
    var usesClaude: Bool {
        get { choice == .claude }
        set { choice = newValue ? .claude : .automatic }
    }
}
