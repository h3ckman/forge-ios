// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import SwiftUI
import UIKit

/// The object-in-focus layer over a synthetic camera frame (a box of known size on a table,
/// `SyntheticFrames`), shown as the fake engine shows frames: turned upright, filling the
/// view. For previews and snapshot tests; the Simulator has no camera.
struct DepthOverlayPreviewHost: View {
    @State private var tracker = ObjectInFocusTracker()
    private let frame: CameraFrame
    private let showsUse: Bool

    /// - Parameters:
    ///   - angle: where round the box the camera stands, radians (0: in front).
    ///   - frames: how many frames from round the box the tracker has seen, ending at `angle`.
    init(angle: Float = 0.5, frames: Int = 4, showsUse: Bool = true) {
        frame = SyntheticFrames.frame(at: angle)
        self.showsUse = showsUse
        let tracker = ObjectInFocusTracker()
        for i in stride(from: frames - 1, through: 0, by: -1) {
            let earlier = i == 0 ? frame : SyntheticFrames.frame(at: angle - Float(i) * 0.25, withImage: false)
            tracker.update(frame: earlier, mask: SyntheticFrames.subjectMask(for: earlier))
        }
        tracker.projection = CameraProjection(frame: frame)
        _tracker = State(initialValue: tracker)
    }

    var body: some View {
        Color.black
            .overlay {
                if let image = frame.image?.cgImage {
                    Image(uiImage: UIImage(cgImage: image, scale: 1, orientation: .right))
                        .resizable()
                        .scaledToFill()
                }
            }
            .clipped()
            .overlay { ObjectInFocusLayer(tracker: tracker, showsUse: showsUse) { _ in } }
            .ignoresSafeArea()
            .environment(\.colorScheme, .dark)
    }
}

#Preview("Object in focus") { DepthOverlayPreviewHost() }
#Preview("From the side") { DepthOverlayPreviewHost(angle: 1.4) }
#Preview("Full screen") { DepthOverlayPreviewHost(showsUse: false) }
#Preview("iPad", traits: .fixedLayout(width: 1024, height: 1366)) { DepthOverlayPreviewHost() }
