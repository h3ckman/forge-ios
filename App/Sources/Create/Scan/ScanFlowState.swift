// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import Observation

/// Where a scan is between its covers (`ScanFlowView`): Object Capture's folders while it runs,
/// Build Model's session from the camera, and what comes once the cover that's up has gone.
/// One cover at a time: the next waits for the last to finish dismissing.
@MainActor @Observable
final class ScanFlowState {
    /// What follows when a cover has finished dismissing.
    enum AfterCover {
        /// Build Model on what the draft has; `build` starts building at once (the walk-around's
        /// review chose Build Model).
        case buildModel(build: Bool)
        case walkAround
        /// Back to the camera on Scan for more photos: taken, or from Photos or Files.
        case addPhotos(ScanReview.PhotoSource)
        /// The model was saved: it goes on the plate.
        case use(ScanModelSession.Saved)
    }

    /// Object Capture, while it runs.
    var objectCapture: ObjectCaptureFolders?
    /// Build Model opened from the camera (the home's comes from `CreateFlow.scanToBuild`).
    var building: ScanModelSession?
    var afterCover: AfterCover?
    /// The next model is built from Object Capture's images alone: Walk Around was chosen after
    /// the photos couldn't be matched.
    var objectCaptureOnly = false
    var errorMessage: String?

    /// Its alert, on the message.
    var showsError: Bool {
        get { errorMessage != nil }
        set { if !newValue { errorMessage = nil } }
    }

    /// A scan cover is up (Object Capture, or Build Model from the camera).
    var isCovering: Bool { objectCapture != nil || building != nil }

    /// Starts Object Capture in the draft's own folders.
    func startObjectCapture(for session: CaptureSession) {
        do {
            let folders = try session.prepareObjectCapture()
            objectCapture = ObjectCaptureFolders(images: folders.images, checkpoint: folders.checkpoint)
        } catch {
            objectCaptureOnly = false
            errorMessage = error.localizedDescription
        }
    }

    /// Build Model on what the draft has: Object Capture's images or enough photos; nil when
    /// there's nothing to build from yet. A size still in its field counts, as in Save and Make It.
    func model(for session: CaptureSession, build: Bool = false) -> ScanModelSession? {
        session.commitSizeBeingTyped()
        let onlyObjectCapture = objectCaptureOnly && session.record.objectCaptureImages != nil
        objectCaptureOnly = false
        guard let source = onlyObjectCapture ? .objectCapture : session.scanSource else { return nil }
        let scan = ScanModelSession(capture: session, source: source)
        if build, Reconstruction.isSupported { scan.reconstruct() }
        return scan
    }
}
