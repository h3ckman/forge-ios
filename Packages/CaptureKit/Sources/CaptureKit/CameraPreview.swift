// SPDX-License-Identifier: MPL-2.0
#if os(iOS)
import SwiftUI

/// Shows `camera`'s live preview. Taps and long presses report the point in the preview's
/// coordinates, which is what `LiveCamera.depthPoint(at:)` and `focus(at:lock:)` expect.
public struct CameraPreview: UIViewRepresentable {
    let camera: LiveCamera
    let onTap: ((CGPoint) -> Void)?
    let onLongPress: ((CGPoint) -> Void)?

    public init(camera: LiveCamera, onTap: ((CGPoint) -> Void)? = nil, onLongPress: ((CGPoint) -> Void)? = nil) {
        self.camera = camera
        self.onTap = onTap
        self.onLongPress = onLongPress
    }

    public func makeUIView(context: Context) -> UIView {
        let view = camera.makePreviewView()
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped(_:)))
        view.addGestureRecognizer(tap)
        let press = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pressed(_:)))
        press.minimumPressDuration = 0.6
        view.addGestureRecognizer(press)
        return view
    }

    public func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.onTap = onTap
        context.coordinator.onLongPress = onLongPress
    }

    public func makeCoordinator() -> Coordinator { Coordinator(onTap: onTap, onLongPress: onLongPress) }

    @MainActor public final class Coordinator: NSObject {
        var onTap: ((CGPoint) -> Void)?
        var onLongPress: ((CGPoint) -> Void)?
        init(onTap: ((CGPoint) -> Void)?, onLongPress: ((CGPoint) -> Void)?) {
            self.onTap = onTap
            self.onLongPress = onLongPress
        }
        @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view else { return }
            onTap?(gesture.location(in: view))
        }
        @objc func pressed(_ gesture: UILongPressGestureRecognizer) {
            guard gesture.state == .began, let view = gesture.view else { return }
            onLongPress?(gesture.location(in: view))
        }
    }
}
#endif
