// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat

/// What opens the camera cover: the goal it starts on, and the view it zooms out of in the
/// home's namespace (nil when it opens by itself, such as on arrival with Open Create on the
/// Camera).
struct CreateCameraRequest: Identifiable, Hashable {
    let id = UUID()
    var goal: CaptureGoal
    var zoomSource: String?

    /// The hero's two buttons, as zoom sources.
    static let partSource = "create.camera.part"
    static let scanSource = "create.camera.scan"
}
