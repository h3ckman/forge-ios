// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import SwiftUI

/// A scan's covers over `content`, in today's order: Object Capture, then Build Model, one at a
/// time, the next once the last has finished dismissing. Build Model's Walk Around starts Object
/// Capture with its images alone; its Add Photos and Use hand back to the host (the camera adds
/// photos, the flow puts the model on the plate). The camera hosts it over its feed; the home
/// hosts it for the typing page's Make It.
struct ScanFlowView<Content: View>: View {
    @Bindable var state: ScanFlowState
    let session: CaptureSession
    @Binding var building: ScanModelSession?
    /// The saved model, once Build Model has gone.
    let onUse: (ScanModelSession.Saved) -> Void
    /// More photos for the scan, once the cover has gone.
    let onAddPhotos: (ScanReview.PhotoSource) -> Void
    /// A cover has gone and nothing follows.
    let onIdle: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        content
            .fullScreenCover(item: $state.objectCapture, onDismiss: coverDismissed) { folders in
                ObjectCaptureFlow(images: folders.images, checkpoint: folders.checkpoint,
                                  size: .lidar(in: session.record.dimensions)) { outcome in
                    switch outcome {
                    case .captured(let walkAround, let then):
                        session.objectCaptureFinished(walkAround)
                        switch then {
                        case .makeModel: state.afterCover = .buildModel(build: true)
                        case .review: state.afterCover = .buildModel(build: false)
                        case .addPhotos(let source):
                            state.objectCaptureOnly = false
                            state.afterCover = .addPhotos(source)
                        }
                    case .cancelled:
                        state.objectCaptureOnly = false
                    }
                    state.objectCapture = nil
                }
            }
            .fullScreenCover(item: $building, onDismiss: coverDismissed) { scan in
                ScanBuildView(session: scan,
                              onUse: { saved in
                                  state.afterCover = .use(saved)
                                  building = nil
                              },
                              onClose: { building = nil },
                              onWalkAround: LiveCamera.supportsObjectCapture ? {
                                  state.afterCover = .walkAround
                                  building = nil
                              } : nil,
                              onAddPhotos: { source in
                                  state.afterCover = .addPhotos(source)
                                  building = nil
                              })
            }
            .alert(Text("Couldn’t Start Object Capture", tableName: "Create", comment: "Scan: Object Capture couldn't start"),
                   isPresented: $state.showsError, presenting: state.errorMessage) { _ in
                Button {} label: { Text("OK", tableName: "Create", comment: "Scan: closes the alert") }
            } message: { message in
                Text(verbatim: message)
            }
    }

    private func coverDismissed() {
        let next = state.afterCover
        state.afterCover = nil
        switch next {
        case .buildModel(let build):
            if let scan = state.model(for: session, build: build) { building = scan } else { onIdle() }
        case .addPhotos(let source):
            onAddPhotos(source)
        case .walkAround:
            state.objectCaptureOnly = true
            state.startObjectCapture(for: session)
            if state.objectCapture == nil { onIdle() }
        case .use(let saved):
            onUse(saved)
        case nil:
            onIdle()
        }
    }
}
