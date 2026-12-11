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
        context.coordinator.camera.target = editor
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
        private weak var oneFingerDrag: UIPanGestureRecognizer?
        /// Pan, pinch, pointer pan, trackpad and wheel: shared with every 3D view.
        let camera: CameraGestures

        init(editor: PlateEditor, onResetView: @escaping () -> Void) {
            self.editor = editor
            self.onResetView = onResetView
            camera = CameraGestures(target: editor)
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

            self.oneFingerDrag = drag
            camera.install(on: view)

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
            // Mouse buttons: the primary drags like a finger; secondary or middle pans (CameraGestures).
            g === oneFingerDrag ? !CameraGestures.isOtherButton(event) : true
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
