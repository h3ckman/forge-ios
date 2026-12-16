// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Capture: the overlays, overlay controls, hidden menus and states a camera screen is made of,
/// over a placeholder or generated feed where the camera sits (Phase 0b, `docs/plans/gallery-capture.md`).
enum CaptureEntries {
    static let all: [GalleryEntry] = [
        coaching, guideFrame, coverageRing, measurement, pins, boundingBox, countdown, level, focus, badges, looks,
        topBar, shutter, modeSwitch, zoom, hudToggles, hiddenMenus, toolTray,
        states, permissionPrimer, captureScreen,
    ]
}
