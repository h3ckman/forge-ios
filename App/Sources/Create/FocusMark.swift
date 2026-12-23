// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Where the person last focused in Scan's photo mode, in the camera view's coordinates; a
/// long press locks it ("AE/AF Lock"). Drawn by the camera screen.
struct FocusMark: Equatable, Identifiable {
    var point: CGPoint
    var locked: Bool
    let id = UUID()
}
