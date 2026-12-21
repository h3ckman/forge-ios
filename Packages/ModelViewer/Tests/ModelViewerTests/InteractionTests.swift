// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3D
import Testing
import simd
@testable import ModelViewer

private func close(_ a: Double, _ b: Double, _ tol: Double = 1e-3) -> Bool { abs(a - b) < tol }
private func close(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ tol: Double = 1e-3) -> Bool { simd_distance(a, b) < tol }

private let viewport = CGSize(width: 800, height: 600)

/// The plate in Sampo3D's viewport as the app puts it there: `ViewportInput` decides what a
/// gesture does from the editor's hit tests, and a renderer that only records the cameras it's
/// asked to draw stands in for wgpu.
@MainActor final class PlateViewport: ViewportRenderer {
    let editor: PlateEditor
    let input = ViewportInput()

    init(_ editor: PlateEditor) {
        self.editor = editor
        input.viewSize = editor.viewport
        input.obscured = editor.obscured
        input.reduceMotion = true
        input.renderer = self
        input.setContent(editor)
        input.onChange = { [weak editor] in editor?.camera = $0 }
        input.refresh()
    }

    var bounds: ViewportBounds? { editor.homeBounds }
    var homeFocus: SIMD3<Float>? { editor.homeFocus }
    func draw(from camera: ViewportCamera) { editor.cameraDidDisplay(camera) }

    /// A one-finger (or Pencil, or long-press) drag from `start` through `points`.
    func drag(_ source: ViewportInput.DragSource = .touch, from start: CGPoint, through points: [CGPoint]) {
        input.dragBegan(source, at: start, location: start)
        for p in points { input.dragChanged(source, to: p) }
        input.dragEnded(source)
    }

    func screen(_ p: SIMD3<Double>) -> CGPoint { editor.displayedCamera.project(SIMD3<Float>(p), in: editor.viewport)!.point }
}

@Suite("Picking and gizmos") @MainActor struct InteractionTests {
    func editorWithCube() -> (PlateEditor, UUID, PlateViewport) {
        let editor = PlateEditor()
        editor.viewport = viewport
        let id = editor.add([ImportedObject(name: "Cube", mesh: .box(size: [20, 20, 20]), placement: nil)])[0]
        return (editor, id, PlateViewport(editor))
    }

    /// What a drag starting at `point` grabs, as Sampo3D's viewport decides it.
    func target(_ editor: PlateEditor, at point: CGPoint, picksUp: Bool = false) -> ViewportDragTarget<GizmoHandle, UUID> {
        ViewportDragTarget(editor.hitTest(point, camera: editor.displayedCamera, in: editor.viewport), picksUp: picksUp)
    }

    @Test func homeShowsTheWholeVolumeFromTheFront() {
        let (editor, _, plate) = editorWithCube()
        let c = editor.displayedCamera
        #expect(editor.cameraIsHome && plate.input.camera == nil)
        #expect(c.position.y < 0 && c.position.z > 0)
        let v = editor.plate.machine.volume
        for x in [v.min.x, v.max.x] { for y in [v.min.y, v.max.y] { for z in [v.min.z, v.max.z] {
            let p = plate.screen([x, y, z])
            #expect(p.x >= 0 && p.x <= viewport.width && p.y >= 0 && p.y <= viewport.height)
        } } }
        // The editor's home is the one Sampo3D's viewport shows.
        #expect(editor.homeCamera == plate.input.home)
    }

    @Test func tapSelectsAndDeselects() {
        let (editor, id, plate) = editorWithCube()
        editor.selection = nil
        plate.input.tap(at: plate.screen([117.5, 117.5, 10]))
        #expect(editor.selection == id)
        plate.input.tap(at: CGPoint(x: 5, y: 5))
        #expect(editor.selection == nil)
    }

    @Test func hitReportsTheFaceNormal() {
        let (editor, id, _) = editorWithCube()
        // Straight down onto the top face.
        let hit = editor.plate.hit(ViewportRay(origin: [117.5, 117.5, 100], direction: [0, 0, -1]))
        #expect(hit?.objectID == id)
        #expect(close(hit!.normal, [0, 0, 1]))
        #expect(close(hit!.point.z, 20))
    }

    @Test func dragOnSelectedObjectMovesItAcrossTheBed() {
        let (editor, id, plate) = editorWithCube()
        let start = plate.screen([117.5, 117.5, 10])
        #expect(target(editor, at: start) == .object(id))
        plate.drag(from: start, through: [CGPoint(x: start.x + 60, y: start.y)])
        let b = editor.plate[id]!.worldBounds
        #expect(b.center.x > 125)
        #expect(close(b.center.x - 117.5, (b.center.x - 117.5).rounded()))  // whole mm from the start
        #expect(close(b.min.z, 0))
        #expect(editor.canUndo)
        editor.undo()
        #expect(close(editor.plate[id]!.worldBounds.center.x, 117.5))
    }

    @Test func handleBehindTheObjectDoesNotStealTheTouch() {
        // A tall phone canvas: the Y arrow starts just behind the cube, right at its top edge on screen.
        let editor = PlateEditor()
        editor.viewport = CGSize(width: 402, height: 874)
        editor.obscuredBottom = 184
        let id = editor.add([ImportedObject(name: "Cube", mesh: .box(size: [20, 20, 20]))])[0]
        let plate = PlateViewport(editor)
        let layout = GizmoLayout(object: editor.plate[id]!, camera: editor.displayedCamera, viewport: editor.viewport)!
        let armStart = plate.screen(layout.armSegment(.moveAxis(.y))!.start)
        let onCube = CGPoint(x: armStart.x, y: armStart.y + 3)
        #expect(editor.plate.hit(editor.displayedCamera.ray(through: onCube, in: editor.viewport)) != nil)
        #expect(target(editor, at: onCube) == .object(id))
        // Dragging sideways moves the cube sideways.
        plate.drag(from: onCube, through: [CGPoint(x: onCube.x - 60, y: onCube.y)])
        let c = editor.plate[id]!.worldBounds.center
        #expect(c.x < 110)
        #expect(abs(c.y - 117.5) < 3)
    }

    @Test func dragOnBackgroundOrbits() {
        let (editor, _, plate) = editorWithCube()
        let yaw = editor.displayedCamera.yaw
        #expect(target(editor, at: CGPoint(x: 10, y: 10)) == .camera)
        plate.drag(from: CGPoint(x: 10, y: 10), through: [CGPoint(x: 60, y: 10)])
        #expect(editor.displayedCamera.yaw != yaw)
        #expect(!editor.cameraIsHome && editor.camera == editor.displayedCamera)
        #expect(editor.history.undoStack.count == 1)  // only the add: orbiting isn't an edit
    }

    @Test func unselectedObjectNeedsALongPress() {
        let (editor, id, plate) = editorWithCube()
        editor.selection = nil
        let p = plate.screen([117.5, 117.5, 10])
        #expect(target(editor, at: p) == .camera)
        #expect(target(editor, at: p, picksUp: true) == .object(id))
        plate.drag(.longPress, from: p, through: [CGPoint(x: p.x + 40, y: p.y)])
        #expect(editor.selection == id)
        #expect(editor.plate[id]!.worldBounds.center.x > 120)
    }

    @Test func moveArrowSnapsAlongX() {
        let (editor, id, plate) = editorWithCube()
        let o = editor.plate[id]!
        let layout = GizmoLayout(object: o, camera: editor.displayedCamera, viewport: viewport)!
        let end = layout.armSegment(.moveAxis(.x))!.end
        let tip = plate.screen(end)
        #expect(target(editor, at: tip) == .handle(.moveAxis(.x)))
        plate.input.dragBegan(.touch, at: tip, location: tip)
        plate.input.dragChanged(.touch, to: plate.screen(end + [12.3, 0, 0]))
        #expect(editor.dragReadout == "X +12.0 mm")
        plate.input.dragEnded(.touch)
        #expect(close(editor.plate[id]!.worldBounds.center, [129.5, 117.5, 10], 1e-6))
    }

    @Test func rotateRingSnapsTo15Degrees() {
        let (editor, id, plate) = editorWithCube()
        editor.mode = .rotate
        let o = editor.plate[id]!
        let layout = GizmoLayout(object: o, camera: editor.displayedCamera, viewport: viewport)!
        // Grab the Z ring on its right, then go a quarter turn counter-clockwise seen from above.
        let ring = layout.ringPoints(.z, count: 64)
        let rightmost = ring.max { $0.x < $1.x }!
        let p0 = plate.screen(rightmost)
        #expect(target(editor, at: p0) == .handle(.ring(.z)))
        let path = (1...10).map { k in
            let a = Double(k) / 10 * 0.5 * .pi
            return plate.screen(layout.center + SIMD3(cos(a), sin(a), 0) * layout.ringRadius(.z))
        }
        plate.drag(from: p0, through: path)
        let angle = editor.plate[id]!.transform.eulerDegrees.z
        #expect(close(angle / 15, (angle / 15).rounded(), 1e-6))
        #expect(angle > 60 && angle < 120)
    }

    @Test func uniformScale() {
        let (editor, id, plate) = editorWithCube()
        editor.mode = .scale
        let layout = GizmoLayout(object: editor.plate[id]!, camera: editor.displayedCamera, viewport: viewport)!
        let c = plate.screen(layout.center)
        let start = plate.screen(layout.uniformHandlePosition)
        #expect(target(editor, at: start) == .handle(.scaleUniform))
        // Twice as far from the center on screen: twice the size.
        plate.drag(from: start, through: [CGPoint(x: c.x + (start.x - c.x) * 2, y: c.y + (start.y - c.y) * 2)])
        // Ruling (forge-ios#395): within 1e-4 mm, not 1e-6: Sampo3D's camera projects in Float.
        #expect(close(editor.plate[id]!.worldBounds.size, [40, 40, 40], 1e-4))
        #expect(close(editor.plate[id]!.worldBounds.min.z, 0))
    }

    @Test func pencilDragsFinelyAndCyclesTheMode() {
        let (editor, id, plate) = editorWithCube()
        editor.selection = nil
        let p = plate.screen([117.5, 117.5, 10])
        // The Pencil picks up any object.
        plate.drag(.pencil, from: p, through: [CGPoint(x: p.x + 1, y: p.y)])
        #expect(editor.selection == id)
        plate.input.pencilAction()
        #expect(editor.mode == .rotate)
        #expect(editor.pencilModeChanges == 1)
    }

    @Test func twoAndThreeFingerTapsUndoAndRedo() {
        let (editor, id, plate) = editorWithCube()
        plate.input.undoTapsEnabled = true
        editor.center(id)
        let steps = editor.history.undoStack.count
        plate.input.multiFingerTap(touches: 2)
        #expect(editor.history.undoStack.count == steps - 1)
        plate.input.multiFingerTap(touches: 3)
        #expect(editor.history.undoStack.count == steps)
    }

    @Test func plainArrowsNudgeTheSelectionAndOrbitWithout() {
        let (editor, id, plate) = editorWithCube()
        plate.input.keyPressed(.init(.rightArrow), app: editor.keyPressed)
        #expect(close(editor.plate[id]!.worldBounds.center.x, 118.5))
        editor.selection = nil
        let yaw = editor.displayedCamera.yaw
        plate.input.keyPressed(.init(.rightArrow), app: editor.keyPressed)
        #expect(editor.displayedCamera.yaw != yaw)
    }

    @Test func doubleTapFitsTheObjectAndGoesHomeOverEmptySpace() {
        let (editor, _, plate) = editorWithCube()
        plate.input.doubleTap(at: plate.screen([117.5, 117.5, 10]))
        #expect(!editor.cameraIsHome)
        #expect(close(SIMD3<Double>(editor.displayedCamera.target), [117.5, 117.5, 10], 1e-3))
        plate.input.doubleTap(at: CGPoint(x: 5, y: 5))
        #expect(editor.cameraIsHome)
    }

    @Test func layFlatNeedsTwoTaps() {
        let (editor, id, plate) = editorWithCube()
        editor.isPickingFace = true
        let front = plate.screen([117.5, 107.5, 10])  // front face
        plate.input.tap(at: front)
        #expect(editor.layFlatPreview?.objectID == id)
        #expect(close(editor.layFlatPreview!.normal, [0, -1, 0]))
        #expect(!editor.canUndo || editor.history.undoStack.count == 1)
        plate.input.tap(at: front)
        #expect(editor.isPickingFace == false)
        #expect(editor.history.undoName == "Lay on Face")
        #expect(close(simd_act(editor.plate[id]!.transform.rotation, [0, -1, 0]), [0, 0, -1], 1e-6))
    }

    @Test func numericSizeKeepsProportions() {
        let (editor, id, _) = editorWithCube()
        editor.setSize(id, [50, 20, 20], uniform: true)
        #expect(close(editor.plate[id]!.worldBounds.size, [50, 50, 50], 1e-6))
        editor.setSize(id, [50, 10, 50], uniform: false)
        #expect(close(editor.plate[id]!.worldBounds.size, [50, 10, 50], 1e-6))
    }
}
