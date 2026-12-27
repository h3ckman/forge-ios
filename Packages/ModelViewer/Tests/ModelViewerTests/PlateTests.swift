// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import simd
@testable import ModelViewer

private func close(_ a: Double, _ b: Double, _ tol: Double = 1e-3) -> Bool { abs(a - b) < tol }
private func close(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ tol: Double = 1e-3) -> Bool { simd_distance(a, b) < tol }

private func cube(_ size: Float = 20, name: String = "Cube") -> ImportedObject {
    ImportedObject(name: name, mesh: .box(size: SIMD3(repeating: size)), placement: nil)
}

/// A wedge: a 40 × 20 base, 10 high at the back, sloping to 0 at the front.
private func wedge() -> TriangleMesh {
    let p: [SIMD3<Float>] = [[0, 0, 0], [40, 0, 0], [40, 20, 0], [0, 20, 0], [40, 20, 10], [0, 20, 10]]
    let i: [UInt32] = [0, 2, 1, 0, 3, 2,  // bottom
                       0, 1, 4, 0, 4, 5,  // slope
                       3, 5, 4, 3, 4, 2,  // back
                       0, 5, 3, 1, 2, 4]  // sides
    return TriangleMesh(positions: p, indices: i).centered().mesh
}

@Suite("Plate") struct PlateTests {
    @Test func ender3ProVolume() {
        let v = MachineDefinition.ender3Pro.volume
        #expect(v.max == [220, 220, 250])
    }

    @Test func aNewBedKeepsPartsWhereTheyWereFromItsMiddle() {
        var plate = Plate()
        let a = plate.add(cube(20, name: "A")), b = plate.add(cube(20, name: "B"))
        plate[b]!.transform.position = [30, 40, 10]
        let before = [a, b].map { plate[$0]!.transform.position - plate.machine.bedCenter }
        plate.move(to: MachineDefinition(name: "Long", bedSize: [300, 200], maxHeight: 400))
        #expect(plate.machine.name == "Long")
        #expect([a, b].map { plate[$0]!.transform.position - plate.machine.bedCenter } == before)
    }

    @MainActor @Test func theEditorsBedChangesUnderEveryUndoStep() {
        let editor = PlateEditor()
        let id = editor.add([cube()])[0]
        editor.nudge(dx: 10, dy: 0)
        let revision = editor.plateRevision, drawn = editor.revision
        let bed = MachineDefinition(name: "Big", bedSize: [300, 300], maxHeight: 400)
        editor.setMachine(bed)
        #expect(editor.plate.machine == bed)
        #expect(editor.plateRevision == revision, "nothing a slice depends on moved")
        #expect(editor.revision != drawn, "the canvas draws the new bed")
        #expect(close(editor.plate[id]!.transform.position, [160, 150, 10]))
        editor.undo()
        #expect(editor.plate.machine == bed)
        #expect(close(editor.plate[id]!.transform.position, [150, 150, 10]))
        editor.redo()
        #expect(editor.plate.machine == bed)
        #expect(close(editor.plate[id]!.transform.position, [160, 150, 10]))
    }

    @MainActor @Test func theHomeViewFramesTheNewBed() {
        let editor = PlateEditor()
        let before = editor.displayedCamera.distance
        editor.setMachine(MachineDefinition(name: "Big", bedSize: [400, 400], maxHeight: 400))
        #expect(editor.displayedCamera.distance > before)
        #expect(editor.cameraIsHome)
    }

    @Test func addPlacesOnBedCenterAndFits() {
        var plate = Plate()
        let id = plate.add(cube())
        let b = plate[id]!.worldBounds
        #expect(close(b.min.z, 0))
        #expect(close(b.center.x, 110) && close(b.center.y, 110))
        #expect(plate.fit(of: plate[id]!) == .fits)
    }

    @Test func secondObjectDoesNotOverlap() {
        var plate = Plate()
        let a = plate.add(cube())
        let b = plate.add(cube())
        #expect(!plate[a]!.worldBounds.footprintIntersects(plate[b]!.worldBounds))
        #expect(plate.allFit)
    }

    @Test func threeMFPlacementIsKeptWhenItFits() {
        var plate = Plate()
        let id = plate.add(ImportedObject(name: "x", mesh: .box(size: [10, 10, 10]), placement: [30, 40, 5]))
        #expect(close(plate[id]!.worldBounds.center, [30, 40, 5]))
    }

    @Test func fitWarnsBySide() {
        var plate = Plate()
        let id = plate.add(cube(300))
        guard case .outside(let sides) = plate.fit(of: plate[id]!) else { Issue.record("should not fit"); return }
        #expect(sides == [.left, .right, .front, .back, .top])
        #expect(!plate.allFit)
    }

    @Test func centerAndDropToBed() {
        var plate = Plate()
        let id = plate.add(cube())
        plate[id]!.transform.position = [10, 10, 50]
        plate.center(id)
        let b = plate[id]!.worldBounds
        #expect(close(b.center, [110, 110, 10]))
    }

    @Test func layFlatOnPickedFace() {
        var plate = Plate()
        let id = plate.add(ImportedObject(name: "Wedge", mesh: wedge(), placement: nil))
        // The slope's outward normal points forward and up.
        let slope = simd_normalize(SIMD3<Double>(0, -10, 20))
        plate.layFlat(id, worldNormal: slope)
        let o = plate[id]!
        #expect(close(o.worldBounds.min.z, 0))
        // The slope now faces down: its normal, rotated, is −Z.
        #expect(close(simd_act(o.transform.rotation, slope), [0, 0, -1], 1e-6))
    }

    @Test func autoLayFlatPicksLargestRestingFace() {
        var plate = Plate()
        let id = plate.add(ImportedObject(name: "Wedge", mesh: wedge(), placement: nil))
        // Tip it over first so the bottom isn't down.
        plate[id]!.transform.rotation = simd_quatd(angle: .pi / 2, axis: [1, 0, 0])
        plate.dropToBed(id)
        let n = plate.autoLayFlat(id)
        #expect(n != nil)
        // The slope (40 × 22.4) is bigger than the bottom (40 × 20) and the object rests on it:
        // its height is then the wedge's cross-section height over the slope.
        let o = plate[id]!
        #expect(close(o.worldBounds.size.z, 20 * 10 / simd_length(SIMD2<Double>(20, 10)), 1e-2))
    }

    @Test func layFlatHandlesUpsideDown() {
        var plate = Plate()
        let id = plate.add(cube())
        plate.layFlat(id, worldNormal: [0, 0, 1])  // top face down: half a turn
        #expect(close(plate[id]!.worldBounds.size, [20, 20, 20]))
        #expect(close(plate[id]!.worldBounds.min.z, 0))
    }

    @Test func arrangeSeparatesEverything() {
        var plate = Plate()
        for n in 0..<6 { plate.add(cube(30, name: "c\(n)")) }
        for i in plate.objects.indices { plate.objects[i].transform.position = [110, 110, 15] }
        let order = plate.objects.map(\.id)
        plate.arrange()
        #expect(plate.objects.map(\.id) == order)
        let boxes = plate.objects.map(\.worldBounds)
        for i in boxes.indices { for j in boxes.indices where i < j { #expect(!boxes[i].footprintIntersects(boxes[j])) } }
        #expect(plate.allFit)
    }

    @Test func eulerRoundTrip() {
        var t = ObjectTransform()
        t.eulerDegrees = [10, 20, 30]
        let e = t.eulerDegrees
        #expect(close(e, [10, 20, 30], 1e-6))
    }

    @Test func snapping() {
        var s = Snapping()
        #expect(s.snapMove(2.6) == 3)
        #expect(s.snapAngle(degrees: 22) == 15)
        #expect(close(s.snapScale(1.12), 1.10))
        #expect(close(Snapping.fine.snapAngle(degrees: 22.4), 22))
        s.isEnabled = false
        #expect(s.snapMove(2.6) == 2.6)
    }

    @Test func historyUndoRedo() {
        var plate = Plate()
        var history = PlateHistory()
        history.record(plate, selection: nil, name: "Add")
        let id = plate.add(cube())
        let step = history.undo(current: plate, selection: id)
        #expect(step?.plate.objects.isEmpty == true)
        #expect(history.canRedo)
        let redo = history.redo(current: step!.plate, selection: nil)
        #expect(redo?.plate.objects.count == 1)
    }
}
