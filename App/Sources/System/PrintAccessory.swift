// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

// Stands in for the current-print bar's `.hidesPrintBar()` (docs/plans/navigation-build.md,
// "The print bar"), which the tab bar work defines in this file; theirs replaces this one.

extension View {
    /// Hides the current-print bar while this screen shows.
    func hidesPrintBar() -> some View { self }
}
