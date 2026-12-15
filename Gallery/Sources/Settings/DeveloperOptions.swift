// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Settings › Developer's switches that aren't part of the environment: overlays, and registry
/// ids on cards. They stay for the session.
@Observable @MainActor final class DeveloperOptions {
    var showsLayoutBounds = false
    var showsSmallTapTargets = false
    var showsSafeAreas = false
    var showsRegistryIDs = false
}

extension View {
    /// Draws the developer overlays Settings › Developer turns on, over the whole window.
    func developerOverlays() -> some View { self }
}
