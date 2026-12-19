// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Opens a generator's editor by its manifest id, with the draft it can fill from. Set by the
/// Generators effort, which presents the editor as a full-screen cover (UI-7); with none set,
/// Create shows no generator to open.
struct OpenGeneratorAction {
    var open: @MainActor (String, CaptureSession?) -> Void

    @MainActor func callAsFunction(_ id: String, session: CaptureSession? = nil) {
        open(id, session)
    }
}

extension EnvironmentValues {
    @Entry var openGenerator: OpenGeneratorAction?
}
