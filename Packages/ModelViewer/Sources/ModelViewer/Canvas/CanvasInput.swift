// SPDX-License-Identifier: AGPL-3.0-only
#if os(iOS)
import SwiftUI
import UIKit

/// Touch, Pencil, pointer, and trackpad input for the canvas, as UIKit gesture recognizers on
/// a transparent view over the RealityView. UIKit because the canvas needs what SwiftUI
/// gestures don't expose: two-finger pans, the touch type (finger vs Pencil), mouse buttons,
/// scroll wheels vs trackpad scrolls, and Pencil double-tap and squeeze.
///
/// The gestures (forge docs/ui-design.md, "The 3D canvas, the same everywhere"):
/// - one finger: on empty space orbits; on the selected object or a handle drags it;
///   a long press picks up any object. The Pencil always grabs (objects and handles) with
///   finer snapping, so fingers can orbit while the Pencil works.
/// - two fingers: pan; pinch: zoom; tap with two fingers: undo; three fingers: redo.
/// - tap selects; double-tap on empty space resets the view.
/// - pointer: drag orbits (or drags a handle), right or middle drag pans, the wheel zooms,
///   trackpad two-finger scroll pans; ⇧ held while dragging turns snapping off.
struct CanvasInput: UIViewRepresentable {
    let editor: PlateEditor
    var onResetView: () -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isMultipleTouchEnabled = true
        context.coordinator.install(on: view)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.editor = editor
        context.coordinator.onResetView = onResetView
    }

    func makeCoordinator() -> Coordinator { Coordinator(editor: editor, onResetView: onResetView) }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate, UIPencilInteractionDelegate {
        var editor: PlateEditor
        var onResetView: () -> Void
        private var lastTouchWasPencil = false
        /// Where the finger (or Pencil, or pointer) came down, recorded as the touch begins.
        private var touchDown: CGPoint?
        private var dragging = false
        private var lastPinch: CGFloat = 1
        private var lastPan: CGPoint = .zero
        private weak var twoFingerPan: UIPanGestureRecognizer?
        private weak var pinch: UIPinchGestureRecognizer?
        private weak var pointerPan: UIPanGestureRecognizer?
        private weak var oneFingerDrag: UIPanGestureRecognizer?

        init(editor: PlateEditor, onResetView: @escaping () -> Void) {
            self.editor = editor
            self.onResetView = onResetView
        }

        func install(on view: UIView) {
            let drag = UIPanGestureRecognizer(target: self, action: #selector(oneFingerDrag(_:)))
            drag.maximumNumberOfTouches = 1
            drag.delegate = self
            view.addGestureRecognizer(drag)

            let longPress = UILongPressGestureRecognizer(target: self, action: #selector(longPress(_:)))
            longPress.minimumPressDuration = 0.35
            longPress.allowedTouchTypes = [UITouch.TouchType.direct.rawValue as NSNumber]
            longPress.delegate = self
            view.addGestureRecognizer(longPress)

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

            // Pointer: right or middle button drags pan (sorted by button in shouldReceive event).
            let pointerPan = UIPanGestureRecognizer(target: self, action: #selector(cameraPan(_:)))
            pointerPan.allowedTouchTypes = [UITouch.TouchType.indirectPointer.rawValue as NSNumber]
            pointerPan.delegate = self
            view.addGestureRecognizer(pointerPan)
            self.pointerPan = pointerPan
            self.oneFingerDrag = drag

            // Trackpad two-finger scroll pans; a mouse wheel zooms.
            let trackpad = UIPanGestureRecognizer(target: self, action: #selector(cameraPan(_:)))
            trackpad.allowedScrollTypesMask = .continuous
            trackpad.maximumNumberOfTouches = 0
            view.addGestureRecognizer(trackpad)
            let wheel = UIPanGestureRecognizer(target: self, action: #selector(wheel(_:)))
            wheel.allowedScrollTypesMask = .discrete
            wheel.maximumNumberOfTouches = 0
            view.addGestureRecognizer(wheel)

            let tap = UITapGestureRecognizer(target: self, action: #selector(tap(_:)))
            view.addGestureRecognizer(tap)
            let doubleTap = UITapGestureRecognizer(target: self, action: #selector(doubleTap(_:)))
            doubleTap.numberOfTapsRequired = 2
            view.addGestureRecognizer(doubleTap)

            let undo = UITapGestureRecognizer(target: self, action: #selector(undoTap))
            undo.numberOfTouchesRequired = 2
            undo.allowedTouchTypes = [UITouch.TouchType.direct.rawValue as NSNumber]
            view.addGestureRecognizer(undo)
            let redo = UITapGestureRecognizer(target: self, action: #selector(redoTap))
            redo.numberOfTouchesRequired = 3
            redo.allowedTouchTypes = [UITouch.TouchType.direct.rawValue as NSNumber]
            view.addGestureRecognizer(redo)
            undo.require(toFail: redo)

            let pencil = UIPencilInteraction(delegate: self)
            view.addInteraction(pencil)
        }

        // MARK: Recognizer delegate

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            lastTouchWasPencil = touch.type == .pencil
            if g === oneFingerDrag { touchDown = touch.location(in: g.view) }
            return true
        }

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive event: UIEvent) -> Bool {
            // Mouse buttons: the primary drags like a finger; secondary or middle pans.
            let other = event.buttonMask.contains(.secondary) || event.buttonMask.contains(.button(3))
            if g === pointerPan { return other }
            if g === oneFingerDrag { return !other }
            return true
        }

        func gestureRecognizer(_ a: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith b: UIGestureRecognizer) -> Bool {
            // Two-finger pan and pinch together, like Maps.
            (a === twoFingerPan && b === pinch) || (a === pinch && b === twoFingerPan)
        }

        // MARK: Actions

        @objc func oneFingerDrag(_ g: UIPanGestureRecognizer) {
            let p = g.location(in: g.view)
            let snap = !g.modifierFlags.contains(.shift)
            switch g.state {
            case .began:
                // A pan begins only after the finger has moved ~10 pt, which on a small object
                // is already off it: decide what was grabbed from where the finger came down.
                let down = touchDown ?? p
                // The Pencil grabs any object directly; a finger grabs only the selected one.
                let pencil = lastTouchWasPencil
                editor.beginDrag(at: down, pickUp: pencil, fine: pencil)
                editor.continueDrag(to: p, snap: snap)
                dragging = true
            case .changed:
                editor.continueDrag(to: p, snap: snap)
            case .ended:
                editor.endDrag()
                dragging = false
            case .cancelled, .failed:
                editor.cancelDrag()
                dragging = false
            default: break
            }
        }

        @objc func longPress(_ g: UILongPressGestureRecognizer) {
            let p = g.location(in: g.view)
            switch g.state {
            case .began:
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                editor.beginDrag(at: p, pickUp: true)
            case .changed:
                editor.continueDrag(to: p, snap: true)
            case .ended:
                editor.endDrag()
            case .cancelled, .failed:
                editor.cancelDrag()
            default: break
            }
        }

        @objc func cameraPan(_ g: UIPanGestureRecognizer) {
            let t = g.translation(in: g.view)
            switch g.state {
            case .began: lastPan = t
            case .changed:
                editor.pan(dx: Double(t.x - lastPan.x), dy: Double(t.y - lastPan.y))
                lastPan = t
            default: lastPan = .zero
            }
        }

        @objc func pinch(_ g: UIPinchGestureRecognizer) {
            switch g.state {
            case .began: lastPinch = g.scale
            case .changed:
                editor.zoom(by: Double(g.scale / max(lastPinch, 0.001)))
                lastPinch = g.scale
            default: lastPinch = 1
            }
        }

        @objc func wheel(_ g: UIPanGestureRecognizer) {
            guard g.state == .changed || g.state == .began else { return }
            let dy = g.translation(in: g.view).y
            g.setTranslation(.zero, in: g.view)
            guard dy != 0 else { return }
            editor.zoom(by: pow(OrbitCamera.zoomStep, Double(dy) / 10))
        }

        @objc func tap(_ g: UITapGestureRecognizer) {
            editor.tap(at: g.location(in: g.view))
        }

        @objc func doubleTap(_ g: UITapGestureRecognizer) {
            if editor.dragTarget(at: g.location(in: g.view), pickUp: true) == .camera { onResetView() }
        }

        @objc func undoTap() { editor.undo() }
        @objc func redoTap() { editor.redo() }

        // MARK: Pencil double-tap and squeeze: cycle move → rotate → scale.

        func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveTap tap: UIPencilInteraction.Tap) {
            cycleMode()
        }

        func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze) {
            if squeeze.phase == .ended { cycleMode() }
        }

        private func cycleMode() {
            let all = GizmoMode.allCases
            editor.mode = all[(all.firstIndex(of: editor.mode)! + 1) % all.count]
            UISelectionFeedbackGenerator().selectionChanged()
        }
    }
}
#endif
