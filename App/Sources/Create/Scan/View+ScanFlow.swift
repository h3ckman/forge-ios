// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

extension View {
    /// A scan's covers over this view (`ScanFlowView`).
    func scanFlow(state: ScanFlowState, session: CaptureSession, building: Binding<ScanModelSession?>,
                  onUse: @escaping (ScanModelSession.Saved) -> Void, onAddPhotos: @escaping (ScanReview.PhotoSource) -> Void,
                  onIdle: @escaping () -> Void) -> some View {
        ScanFlowView(state: state, session: session, building: building, onUse: onUse, onAddPhotos: onAddPhotos, onIdle: onIdle) {
            self
        }
    }
}
