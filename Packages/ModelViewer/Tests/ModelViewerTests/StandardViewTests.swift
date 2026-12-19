// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import simd
@testable import ModelViewer

private func close(_ a: Double, _ b: Double, _ tol: Double = 1e-6) -> Bool { abs(a - b) < tol }
private func close(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ tol: Double = 1e-6) -> Bool { simd_distance(a, b) < tol }

@Suite("Standard views") @MainActor struct StandardViewTests {
    nonisolated private static let sides: [(StandardView, Double, SIMD3<Double>)] = [
        (.front, 0, SIMD3(0, -1, 0)),
        (.back, Double.pi, SIMD3(0, 1, 0)),
        (.left, 3 * Double.pi / 2, SIMD3(-1, 0, 0)),
        (.right, Double.pi / 2, SIMD3(1, 0, 0)),
    ]

    @Test(arguments: Self.sides)
    func sideViewsLookLevelFromTheirSide(view: StandardView, yaw: Double, eyeSide: SIMD3<Double>) {
        #expect(close(view.yaw, yaw))
        #expect(close(view.pitch, 0))
        let camera = OrbitCamera(target: .zero, yaw: view.yaw, pitch: view.pitch, distance: 1)
        #expect(close(camera.backward, eyeSide))
    }

    @Test func topLooksDownAsFarAsTheCameraGoes() {
        #expect(StandardView.top.pitch == OrbitCamera.maxPitch)
        #expect(StandardView.top.yaw == 0)
    }

    @Test func isometricSeesThreeFacesAlike() {
        let camera = OrbitCamera(target: .zero, yaw: StandardView.isometric.yaw, pitch: StandardView.isometric.pitch, distance: 1)
        let b = camera.backward
        #expect(close(abs(b.x), abs(b.y)))
        #expect(close(abs(b.x), b.z))
    }

    @Test func showTurnsTheCameraAndKeepsItsTargetAndDistance() {
        let editor = PlateEditor()
        editor.pan(dx: 30, dy: 10)
        let before = editor.camera
        editor.show(.left, animated: false)
        #expect(close(editor.camera.yaw, StandardView.left.yaw))
        #expect(close(editor.camera.pitch, 0))
        #expect(close(editor.camera.target, before.target))
        #expect(close(editor.camera.distance, before.distance))
        #expect(!editor.cameraIsHome)
    }

    @Test func fitObjectsFramesTheirBoundsWithTheHomeMargin() {
        let editor = PlateEditor()
        editor.viewport = CGSize(width: 800, height: 600)
        editor.add([ImportedObject(name: "cube", mesh: .box(size: [20, 20, 20]))])
        editor.add([ImportedObject(name: "tall", mesh: .box(size: [10, 10, 60]))])
        editor.orbit(dx: 40, dy: -20)
        let yaw = editor.camera.yaw
        let pitch = editor.camera.pitch
        editor.fitObjects(animated: false)

        let bounds = editor.plate.objects.reduce(Box3.empty) { $0.union($1.worldBounds) }
        let camera = editor.camera
        #expect(close(camera.target, bounds.center))
        #expect(close(camera.yaw, yaw) && close(camera.pitch, pitch))
        // The bounds' sphere fills the narrower field of view less 10%.
        let radius = simd_length(bounds.size) / 2
        let halfV = camera.verticalFOV / 2
        let halfH = atan(tan(halfV) * 800 / 600)
        #expect(close(camera.distance, radius * 1.1 / sin(min(halfV, halfH))))
        // So every corner is on screen.
        for x in [bounds.min.x, bounds.max.x] { for y in [bounds.min.y, bounds.max.y] { for z in [bounds.min.z, bounds.max.z] {
            let p = camera.project([x, y, z], viewport: editor.viewport)!.point
            #expect(p.x >= 0 && p.x <= 800 && p.y >= 0 && p.y <= 600)
        } } }
        #expect(!editor.cameraIsHome)
    }

    @Test func fitObjectsOnAnEmptyPlateGoesHome() {
        let editor = PlateEditor()
        editor.orbit(dx: 40, dy: 0)
        editor.fitObjects(animated: false)
        #expect(editor.cameraIsHome)
        #expect(close(editor.camera.yaw, editor.homeCamera.yaw))
    }

    // MARK: An object's numbers, bound by a form

    @Test func objectNumbersReadAndWriteAsOneUndoStepEach() {
        let editor = PlateEditor()
        let id = editor.add([ImportedObject(name: "cube", mesh: .box(size: [20, 20, 20]))])[0]
        let steps = editor.history.undoStack.count

        editor[position: .x, of: id] = 50
        #expect(close(editor[position: .x, of: id], 50))
        #expect(close(editor[position: .x, of: id, millimetersPerUnit: 25.4], 50 / 25.4))
        editor[position: .y, of: id, millimetersPerUnit: 25.4] = 2
        #expect(close(editor[position: .y, of: id], 50.8))

        editor[rotation: .z, of: id] = 30
        #expect(close(editor[rotation: .z, of: id], 30))

        editor[size: .x, of: id, uniform: true] = 40
        #expect(close(editor[size: .z, of: id, uniform: true], 40))
        #expect(close(editor[scalePercent: id, uniform: true], 200))
        editor[scalePercent: id, uniform: false] = 100
        #expect(close(editor[size: .x, of: id, uniform: false], 20))
        #expect(close(editor[size: .y, of: id, uniform: false], 40))

        editor[name: id] = "Bracket"
        #expect(editor[name: id] == "Bracket")
        #expect(editor.history.undoStack.count == steps + 6)

        // Writing what's already there changes nothing.
        editor[position: .x, of: id] = editor[position: .x, of: id]
        editor[name: id] = "Bracket"
        #expect(editor.history.undoStack.count == steps + 6)
        editor.undo()
        #expect(editor[name: id] == "cube")
    }
}
