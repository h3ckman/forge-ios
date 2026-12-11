// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Anything an orbit camera's gestures can drive: the plate editor, a preview's camera.
/// One set of rules for every 3D view (forge docs/ui-design.md, "The 3D canvas, the same
/// everywhere"): rates come from `OrbitCamera`.
@MainActor
public protocol CameraControlling: AnyObject {
    func orbit(dx: Double, dy: Double)
    func pan(dx: Double, dy: Double)
    func zoom(by factor: Double)
}

/// Animates a camera back home over 0.3 s with an ease-out, as the canvas does.
@MainActor
enum CameraAnimation {
    static func run(from start: OrbitCamera, to target: OrbitCamera, apply: @escaping @MainActor (OrbitCamera) -> Void,
                    done: @escaping @MainActor () -> Void = {}) {
        Task { @MainActor in
            let steps = 18
            for i in 1...steps {
                let t = Double(i) / Double(steps)
                apply(start.interpolated(to: target, t: 1 - pow(1 - t, 3)))
                try? await Task.sleep(for: .milliseconds(16))
            }
            done()
        }
    }
}

#if os(iOS)
import SwiftUI
import UIKit

/// The camera half of the canvas's input, as UIKit recognizers: two fingers pan, pinch
/// zooms (both at once, like Maps), a right or middle mouse drag pans, a trackpad
/// two-finger scroll pans, a mouse wheel zooms. `CanvasInput` adds object editing on top;
/// `OrbitInput` adds a one-finger orbit and double-tap reset for views without editing.
@MainActor
final class CameraGestures: NSObject, UIGestureRecognizerDelegate {
    weak var target: (any CameraControlling)?
    private var lastPinch: CGFloat = 1
    private var lastPan: CGPoint = .zero
    private weak var twoFingerPan: UIPanGestureRecognizer?
    private weak var pinch: UIPinchGestureRecognizer?
    private(set) weak var pointerPan: UIPanGestureRecognizer?

    init(target: any CameraControlling) {
        self.target = target
    }

    func install(on view: UIView) {
        let pan = UIPanGestureRecognizer(target: self, action: #selector(cameraPan(_:)))
        pan.minimumNumberOfTouches = 2
        pan.maximumNumberOfTouches = 2
        pan.allowedTouchTypes = [UITouch.TouchType.direct.rawValue as NSNumber]
        pan.delegate = self
        view.addGestureRecognizer(pan)
        twoFingerPan = pan

        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinch(_:)))
        pinch.delegate = self
        view.addGestureRecognizer(pinch)
        self.pinch = pinch

        // Pointer: right or middle button drags pan (the primary button belongs to the caller).
        let pointerPan = UIPanGestureRecognizer(target: self, action: #selector(cameraPan(_:)))
        pointerPan.allowedTouchTypes = [UITouch.TouchType.indirectPointer.rawValue as NSNumber]
        pointerPan.delegate = self
        view.addGestureRecognizer(pointerPan)
        self.pointerPan = pointerPan

        let trackpad = UIPanGestureRecognizer(target: self, action: #selector(cameraPan(_:)))
        trackpad.allowedScrollTypesMask = .continuous
        trackpad.maximumNumberOfTouches = 0
        view.addGestureRecognizer(trackpad)
        let wheel = UIPanGestureRecognizer(target: self, action: #selector(wheel(_:)))
        wheel.allowedScrollTypesMask = .discrete
        wheel.maximumNumberOfTouches = 0
        view.addGestureRecognizer(wheel)
    }

    /// Whether a pointer event uses the secondary or middle button (a pan, not a drag).
    static func isOtherButton(_ event: UIEvent) -> Bool {
        event.buttonMask.contains(.secondary) || event.buttonMask.contains(.button(3))
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive event: UIEvent) -> Bool {
        g === pointerPan ? Self.isOtherButton(event) : true
    }

    func gestureRecognizer(_ a: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith b: UIGestureRecognizer) -> Bool {
        (a === twoFingerPan && b === pinch) || (a === pinch && b === twoFingerPan)
    }

    @objc func cameraPan(_ g: UIPanGestureRecognizer) {
        let t = g.translation(in: g.view)
        switch g.state {
        case .began: lastPan = t
        case .changed:
            target?.pan(dx: Double(t.x - lastPan.x), dy: Double(t.y - lastPan.y))
            lastPan = t
        default: lastPan = .zero
        }
    }

    @objc func pinch(_ g: UIPinchGestureRecognizer) {
        switch g.state {
        case .began: lastPinch = g.scale
        case .changed:
            target?.zoom(by: Double(g.scale / max(lastPinch, 0.001)))
            lastPinch = g.scale
        default: lastPinch = 1
        }
    }

    @objc func wheel(_ g: UIPanGestureRecognizer) {
        guard g.state == .changed || g.state == .began else { return }
        let dy = g.translation(in: g.view).y
        g.setTranslation(.zero, in: g.view)
        guard dy != 0 else { return }
        target?.zoom(by: pow(OrbitCamera.zoomStep, Double(dy) / 10))
    }
}

/// Camera-only input for 3D views that don't edit (Quick Look previews): the canvas's camera
/// gestures, plus one finger or the primary button orbiting and a double-tap going home.
struct OrbitInput: UIViewRepresentable {
    let target: any CameraControlling
    var onResetView: () -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isMultipleTouchEnabled = true
        context.coordinator.install(on: view)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.camera.target = target
        context.coordinator.onResetView = onResetView
    }

    func makeCoordinator() -> Coordinator { Coordinator(target: target, onResetView: onResetView) }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        let camera: CameraGestures
        var onResetView: () -> Void
        private var last: CGPoint = .zero
        private weak var drag: UIPanGestureRecognizer?

        init(target: any CameraControlling, onResetView: @escaping () -> Void) {
            camera = CameraGestures(target: target)
            self.onResetView = onResetView
        }

        func install(on view: UIView) {
            let drag = UIPanGestureRecognizer(target: self, action: #selector(orbit(_:)))
            drag.maximumNumberOfTouches = 1
            drag.delegate = self
            view.addGestureRecognizer(drag)
            self.drag = drag
            camera.install(on: view)
            let doubleTap = UITapGestureRecognizer(target: self, action: #selector(reset))
            doubleTap.numberOfTapsRequired = 2
            view.addGestureRecognizer(doubleTap)
        }

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive event: UIEvent) -> Bool {
            g === drag ? !CameraGestures.isOtherButton(event) : true
        }

        @objc func orbit(_ g: UIPanGestureRecognizer) {
            let t = g.translation(in: g.view)
            switch g.state {
            case .began: last = t
            case .changed:
                camera.target?.orbit(dx: Double(t.x - last.x), dy: Double(t.y - last.y))
                last = t
            default: last = .zero
            }
        }

        @objc func reset() { onResetView() }
    }
}
#endif
