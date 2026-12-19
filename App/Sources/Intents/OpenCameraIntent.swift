// SPDX-License-Identifier: AGPL-3.0-only
import AppIntents
import CaptureKit

/// Opens Create's camera on Part, for the Action button and Shortcuts: the app comes forward,
/// switches to Create, and the home presents the camera. Camera Control from anywhere and the
/// Lock Screen need a locked-capture extension, which is its own issue.
struct OpenCameraIntent: AppIntent {
    static let title: LocalizedStringResource = "Open the Camera"
    static let description = IntentDescription("Opens Thingforge's camera, ready to measure a part.")
    static let supportedModes: IntentModes = .foreground

    @MainActor
    func perform() async throws -> some IntentResult {
        AppRouter.shared.openCreateCamera(.part)
        return .result()
    }
}
