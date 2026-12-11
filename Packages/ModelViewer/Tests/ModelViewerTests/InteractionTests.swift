// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import simd
@testable import ModelViewer

private func close(_ a: Double, _ b: Double, _ tol: Double = 1e-3) -> Bool { abs(a - b) < tol }
private func close(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ tol: Double = 1e-3) -> Bool { simd_distance(a, b) < tol }

private let viewport = CGSize(width: 800, height: 600)

@Suite("Camera") struct CameraTests {
    @Test func homeLooksAtTheBedFromTheFront() {
        let v = MachineDefinition.ender3Pro.volume
        let c = OrbitCamera.home(volumeMin: v.min, volumeMax: v.max, aspect: 4 / 3)
        #expect(c.eye.y < 0 && c.eye.z > 0)
        #expect(close(c.right, [1, 0, 0]))
        // Every corner of the build volume is on screen.
        for x in [v.min.x, v.max.x] { for y in [v.min.y, v.max.y] { for z in [v.min.z, v.max.z] {
            let p = c.project([x, y, z], viewport: viewport)!.point
            #expect(p.x >= 0 && p.x <= viewport.width && p.y >= 0 && p.y <= viewport.height)
        } } }
    }

    @Test func projectAndRayAgree() {
        let v = MachineDefinition.ender3Pro.volume
        var c = OrbitCamera.home(volumeMin: v.min, volumeMax: v.max)
        c.orbit(dx: 37, dy: -12)
        let world = SIMD3<Double>(50, 80, 20)
        let screen = c.project(world, viewport: viewport)!.point
        let ray = c.ray(through: screen, viewport: viewport)
        let along = simd_dot(world - ray.origin, ray.direction)
        #expect(close(ray.point(at: along), world, 1e-6))
    }

    @Test func orbitFollowsTheFinger() {
        var c = OrbitCamera(target: .zero, yaw: 0, pitch: 0.3, distance: 100)
        c.orbit(dx: 10, dy: 0)
        #expect(c.yaw > .pi)  // turned clockwise seen from above: the model turns right
        let p0 = c.pitch
        c.orbit(dx: 0, dy: 10)
        #expect(c.pitch > p0)  // drag down → eye goes up
        c.orbit(dx: 0, dy: 100_000)
        #expect(close(c.pitch, OrbitCamera.maxPitch))
    }

    @Test func panMovesContentWithTheFinger() {
        var c = OrbitCamera(target: [100, 100, 0], yaw: 0, pitch: 0, distance: 300)
        let p = SIMD3<Double>(100, 100, 0)
        let before = c.project(p, viewport: viewport)!.point
        c.pan(dx: 40, dy: 25, viewportHeight: Double(viewport.height))
        let after = c.project(p, viewport: viewport)!.point
        #expect(close(Double(after.x - before.x), 40, 0.5))
        #expect(close(Double(after.y - before.y), 25, 0.5))
    }

    @Test func zoomClamps() {
        var c = OrbitCamera(target: .zero, yaw: 0, pitch: 0, distance: 100)
        c.zoom(by: 2)
        #expect(c.distance == 50)
        c.zoom(by: 1000)
        #expect(c.distance == c.minDistance)
    }
}

@Suite("Picking and gizmos") @MainActor struct InteractionTests {
    func editorWithCube() -> (PlateEditor, UUID) {
        let editor = PlateEditor()
        editor.viewport = viewport
        editor.resetCamera()
        let id = editor.add([ImportedObject(name: "Cube", mesh: .box(size: [20, 20, 20]), placement: nil)])[0]
        return (editor, id)
    }

    @Test func tapSelectsAndDeselects() {
        let (editor, id) = editorWithCube()
        editor.selection = nil
        let center = editor.camera.project([117.5, 117.5, 10], viewport: viewport)!.point
        editor.tap(at: center)
        #expect(editor.selection == id)
        editor.tap(at: CGPoint(x: 5, y: 5))
        #expect(editor.selection == nil)
    }

    @Test func hitReportsTheFaceNormal() {
        let (editor, id) = editorWithCube()
        // Straight down onto the top face.
        let hit = editor.plate.hit(Ray(origin: [117.5, 117.5, 100], direction: [0, 0, -1]))
        #expect(hit?.objectID == id)
        #expect(close(hit!.normal, [0, 0, 1]))
        #expect(close(hit!.point.z, 20))
    }

    @Test func dragOnSelectedObjectMovesItAcrossTheBed() {
        let (editor, id) = editorWithCube()
        let start = editor.camera.project([117.5, 117.5, 10], viewport: viewport)!.point
        #expect(editor.dragTarget(at: start) == .object(id))
        editor.beginDrag(at: start)
        editor.continueDrag(to: CGPoint(x: start.x + 60, y: start.y))
        editor.endDrag()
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
        let layout = GizmoLayout(object: editor.plate[id]!, camera: editor.camera, viewport: editor.viewport)!
        let armStart = editor.camera.project(layout.armSegment(.moveAxis(.y))!.start, viewport: editor.viewport)!.point
        let onCube = CGPoint(x: armStart.x, y: armStart.y + 3)
        #expect(editor.plate.hit(editor.camera.ray(through: onCube, viewport: editor.viewport)) != nil)
        #expect(editor.dragTarget(at: onCube) == .object(id))
        // Dragging sideways moves the cube sideways.
        editor.beginDrag(at: onCube)
        editor.continueDrag(to: CGPoint(x: onCube.x - 60, y: onCube.y))
        editor.endDrag()
        let c = editor.plate[id]!.worldBounds.center
        #expect(c.x < 110)
        #expect(abs(c.y - 117.5) < 3)
    }

    @Test func dragOnBackgroundOrbits() {
        let (editor, _) = editorWithCube()
        let yaw = editor.camera.yaw
        #expect(editor.dragTarget(at: CGPoint(x: 10, y: 10)) == .camera)
        editor.beginDrag(at: CGPoint(x: 10, y: 10))
        editor.continueDrag(to: CGPoint(x: 60, y: 10))
        editor.endDrag()
        #expect(editor.camera.yaw != yaw)
        #expect(editor.history.undoStack.count == 1)  // only the add: orbiting isn't an edit
    }

    @Test func unselectedObjectNeedsALongPress() {
        let (editor, id) = editorWithCube()
        editor.selection = nil
        let p = editor.camera.project([117.5, 117.5, 10], viewport: viewport)!.point
        #expect(editor.dragTarget(at: p) == .camera)
        #expect(editor.dragTarget(at: p, pickUp: true) == .object(id))
    }

    @Test func moveArrowSnapsAlongX() {
        let (editor, id) = editorWithCube()
        let o = editor.plate[id]!
        let layout = GizmoLayout(object: o, camera: editor.camera, viewport: viewport)!
        let end = layout.armSegment(.moveAxis(.x))!.end
        let tip = editor.camera.project(end, viewport: viewport)!.point
        #expect(editor.dragTarget(at: tip) == .handle(.moveAxis(.x)))
        editor.beginDrag(at: tip)
        let further = editor.camera.project(end + [12.3, 0, 0], viewport: viewport)!.point
        editor.continueDrag(to: further)
        #expect(editor.dragReadout == "X +12.0 mm")
        editor.endDrag()
        #expect(close(editor.plate[id]!.worldBounds.center, [129.5, 117.5, 10], 1e-6))
    }

    @Test func rotateRingSnapsTo15Degrees() {
        let (editor, id) = editorWithCube()
        editor.mode = .rotate
        let o = editor.plate[id]!
        let layout = GizmoLayout(object: o, camera: editor.camera, viewport: viewport)!
        // Grab the Z ring on its right, then go a quarter turn counter-clockwise seen from above.
        let ring = layout.ringPoints(.z, count: 64)
        let rightmost = ring.max { $0.x < $1.x }!
        let p0 = editor.camera.project(rightmost, viewport: viewport)!.point
        #expect(editor.dragTarget(at: p0) == .handle(.ring(.z)))
        editor.beginDrag(at: p0)
        for k in 1...10 {
            let a = Double(k) / 10 * 0.5 * .pi
            let q = layout.center + SIMD3(cos(a), sin(a), 0) * layout.ringRadius(.z)
            editor.continueDrag(to: editor.camera.project(q, viewport: viewport)!.point)
        }
        editor.endDrag()
        let angle = editor.plate[id]!.transform.eulerDegrees.z
        #expect(close(angle / 15, (angle / 15).rounded(), 1e-6))
        #expect(angle > 60 && angle < 120)
    }

    @Test func uniformScale() {
        let (editor, id) = editorWithCube()
        editor.mode = .scale
        let layout = GizmoLayout(object: editor.plate[id]!, camera: editor.camera, viewport: viewport)!
        let c = editor.camera.project(layout.center, viewport: viewport)!.point
        let start = editor.camera.project(layout.uniformHandlePosition, viewport: viewport)!.point
        #expect(editor.dragTarget(at: start) == .handle(.scaleUniform))
        editor.beginDrag(at: start)
        // Twice as far from the center on screen: twice the size.
        editor.continueDrag(to: CGPoint(x: c.x + (start.x - c.x) * 2, y: c.y + (start.y - c.y) * 2))
        editor.endDrag()
        #expect(close(editor.plate[id]!.worldBounds.size, [40, 40, 40], 1e-6))
        #expect(close(editor.plate[id]!.worldBounds.min.z, 0))
    }

    @Test func layFlatNeedsTwoTaps() {
        let (editor, id) = editorWithCube()
        editor.isPickingFace = true
        let front = editor.camera.project([117.5, 107.5, 10], viewport: viewport)!.point  // front face
        editor.tap(at: front)
        #expect(editor.layFlatPreview?.objectID == id)
        #expect(close(editor.layFlatPreview!.normal, [0, -1, 0]))
        #expect(!editor.canUndo || editor.history.undoStack.count == 1)
        editor.tap(at: front)
        #expect(editor.isPickingFace == false)
        #expect(editor.history.undoName == "Lay on Face")
        #expect(close(simd_act(editor.plate[id]!.transform.rotation, [0, -1, 0]), [0, 0, -1], 1e-6))
    }

    @Test func numericSizeKeepsProportions() {
        let (editor, id) = editorWithCube()
        editor.setSize(id, [50, 20, 20], uniform: true)
        #expect(close(editor.plate[id]!.worldBounds.size, [50, 50, 50], 1e-6))
        editor.setSize(id, [50, 10, 50], uniform: false)
        #expect(close(editor.plate[id]!.worldBounds.size, [50, 10, 50], 1e-6))
    }
}
