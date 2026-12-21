// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3D
import Testing
import simd
@testable import ModelViewer

private func close(_ a: Double, _ b: Double, _ tol: Double = 1e-6) -> Bool { abs(a - b) < tol }
private func close(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ tol: Double = 1e-6) -> Bool { simd_distance(a, b) < tol }
// Ruling (forge-ios#395): Sampo3D's camera works in Float, so its angles and positions match
// to Float's precision (1e-5 rad, 1e-3 mm at plate distances), not Double's.
private func close(_ a: Float, _ b: Float, _ tol: Float = 1e-5) -> Bool { abs(a - b) < tol }
private func close(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ tol: Float = 1e-3) -> Bool { simd_distance(a, b) < tol }

@Suite("Standard views") @MainActor struct StandardViewTests {
    nonisolated private static let sides: [(StandardView, Float, SIMD3<Float>)] = [
        (.front, 0, SIMD3(0, -1, 0)),
        (.back, Float.pi, SIMD3(0, 1, 0)),
        (.left, 3 * Float.pi / 2, SIMD3(-1, 0, 0)),
        (.right, Float.pi / 2, SIMD3(1, 0, 0)),
    ]

    @Test(arguments: Self.sides)
    func sideViewsLookLevelFromTheirSide(view: StandardView, yaw: Float, eyeSide: SIMD3<Float>) {
        #expect(close(view.yaw, yaw))
        #expect(close(view.pitch, 0))
        let camera = ViewportCamera(target: .zero, yaw: view.yaw, pitch: view.pitch, distance: 1)
        #expect(close(camera.backward, eyeSide, 1e-6))
    }

    @Test func topLooksDownAsFarAsTheCameraGoes() {
        #expect(StandardView.top.pitch == ViewportCamera.pitchRange.upperBound)
        #expect(StandardView.top.yaw == 0)
    }

    @Test func isometricSeesThreeFacesAlike() {
        let camera = ViewportCamera(target: .zero, yaw: StandardView.isometric.yaw, pitch: StandardView.isometric.pitch, distance: 1)
        let b = camera.backward
        #expect(close(abs(b.x), abs(b.y)))
        #expect(close(abs(b.x), b.z))
    }

    @Test func showTurnsTheCameraAndKeepsItsTargetAndDistance() {
        let editor = PlateEditor()
        var panned = editor.displayedCamera
        panned.pan(by: CGSize(width: 30, height: 10), viewHeight: editor.viewport.height)
        editor.camera = panned
        editor.show(.left, animated: false)
        let camera = try! #require(editor.camera)
        #expect(close(camera.yaw, StandardView.left.yaw))
        #expect(close(camera.pitch, 0))
        #expect(close(camera.target, panned.target))
        #expect(close(camera.distance, panned.distance))
        #expect(!editor.cameraIsHome)
    }

    @Test func fitObjectsFramesTheirBoundsWithTheHomeMargin() {
        let editor = PlateEditor()
        editor.viewport = CGSize(width: 800, height: 600)
        editor.add([ImportedObject(name: "cube", mesh: .box(size: [20, 20, 20]))])
        editor.add([ImportedObject(name: "tall", mesh: .box(size: [10, 10, 60]))])
        var orbited = editor.displayedCamera
        orbited.orbit(by: CGSize(width: 40, height: -20))
        editor.camera = orbited
        editor.fitObjects(animated: false)

        let bounds = editor.plate.objects.reduce(Box3.empty) { $0.union($1.worldBounds) }
        let camera = editor.displayedCamera
        #expect(close(camera.target, SIMD3<Float>(bounds.center)))
        #expect(close(camera.yaw, orbited.yaw) && close(camera.pitch, orbited.pitch))
        // The bounds' sphere fills the narrower field of view less 10%.
        let radius = Float(simd_length(bounds.size) / 2)
        let halfV = camera.verticalFieldOfView / 2
        let halfH = atan(tan(halfV) * 800 / 600)
        #expect(abs(camera.distance - radius * 1.1 / sin(min(halfV, halfH))) < 1e-3)
        // So every corner is on screen.
        for x in [bounds.min.x, bounds.max.x] { for y in [bounds.min.y, bounds.max.y] { for z in [bounds.min.z, bounds.max.z] {
            let p = camera.project(SIMD3<Float>(Float(x), Float(y), Float(z)), in: editor.viewport)!.point
            #expect(p.x >= 0 && p.x <= 800 && p.y >= 0 && p.y <= 600)
        } } }
        #expect(!editor.cameraIsHome)
    }

    @Test func fitObjectsOnAnEmptyPlateGoesHome() {
        let editor = PlateEditor()
        var orbited = editor.displayedCamera
        orbited.orbit(by: CGSize(width: 40, height: 0))
        editor.camera = orbited
        editor.fitObjects(animated: false)
        #expect(editor.cameraIsHome)
        #expect(editor.displayedCamera == editor.homeCamera)
    }

    @Test func zoomStepsStayWithinTheHomeLimits() {
        let editor = PlateEditor()
        let home = editor.homeCamera.distance
        editor.zoom(steps: 1)
        #expect(close(try! #require(editor.camera).distance, home / ViewportCamera.zoomStep, 1e-3))
        editor.zoom(steps: -100)
        #expect(close(editor.displayedCamera.distance, ViewportCamera.distanceLimits(home: home).upperBound, 1e-3))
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
