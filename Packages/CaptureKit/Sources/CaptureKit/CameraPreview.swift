// SPDX-License-Identifier: MPL-2.0
#if os(iOS)
import SwiftUI

/// Shows `camera`'s live preview. Taps report the point in the preview's coordinates, which
/// is what `LiveCamera.depthPoint(at:)` expects.
public struct CameraPreview: UIViewRepresentable {
    let camera: LiveCamera
    let onTap: ((CGPoint) -> Void)?

    public init(camera: LiveCamera, onTap: ((CGPoint) -> Void)? = nil) {
        self.camera = camera
        self.onTap = onTap
    }

    public func makeUIView(context: Context) -> UIView {
        let view = camera.makePreviewView()
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped(_:)))
        view.addGestureRecognizer(tap)
        return view
    }

    public func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.onTap = onTap
    }

    public func makeCoordinator() -> Coordinator { Coordinator(onTap: onTap) }

    @MainActor public final class Coordinator: NSObject {
        var onTap: ((CGPoint) -> Void)?
        init(onTap: ((CGPoint) -> Void)?) { self.onTap = onTap }
        @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view else { return }
            onTap?(gesture.location(in: view))
        }
    }
}
#endif
