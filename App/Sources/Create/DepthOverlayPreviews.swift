// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import SwiftUI
import UIKit

/// The object-in-focus layer over a synthetic camera frame (a box of known size on a table,
/// `SyntheticFrames`), filling the view as the camera does: held upright, the sensor image
/// turned a quarter; on its side, as the sensor sees it. For previews and snapshot tests;
/// the Simulator has no camera.
struct DepthOverlayPreviewHost: View {
    @State private var tracker = ObjectInFocusTracker()
    private let frame: CameraFrame
    private let showsUse: Bool
    private let landscape: Bool

    /// - Parameters:
    ///   - angle: where round the box the camera stands, radians (0: in front).
    ///   - frames: how many frames from round the box the tracker has seen, ending at `angle`.
    ///   - landscape: a phone on its side (a window wider than tall).
    init(angle: Float = 0.5, frames: Int = 4, showsUse: Bool = true, landscape: Bool = false) {
        func make(_ angle: Float, image: Bool) -> CameraFrame {
            landscape ? SyntheticFrames.frame(at: angle, withImage: image) : SyntheticFrames.portraitFrame(at: angle, withImage: image)
        }
        frame = make(angle, image: true)
        self.showsUse = showsUse
        self.landscape = landscape
        let tracker = ObjectInFocusTracker()
        for i in stride(from: frames - 1, through: 0, by: -1) {
            let earlier = i == 0 ? frame : make(angle - Float(i) * 0.25, image: false)
            tracker.update(frame: earlier, mask: SyntheticFrames.subjectMask(for: earlier))
        }
        tracker.projection = CameraProjection(frame: frame, display: landscape ? .landscapeFill : .portraitFill)
        _tracker = State(initialValue: tracker)
    }

    var body: some View {
        Color.black
            .overlay {
                if let image = frame.image?.cgImage {
                    Image(uiImage: UIImage(cgImage: image, scale: 1, orientation: landscape ? .up : .right))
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
#Preview("On its side", traits: .landscapeLeft) { DepthOverlayPreviewHost(landscape: true) }
#Preview("iPad", traits: .fixedLayout(width: 1024, height: 1366)) { DepthOverlayPreviewHost() }
