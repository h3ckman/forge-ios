// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit
import SwiftUI
import Testing
import ForgeUI
import ModelViewer
import simd
@testable import Forge

@Suite("Kept plates") @MainActor struct KeptPlatesTests {
    /// A store in a fresh temporary folder, removed by the caller.
    static func store() -> KeptPlates {
        KeptPlates(folder: URL.temporaryDirectory.appending(path: "KeptPlatesTests-\(UUID().uuidString)", directoryHint: .isDirectory))
    }

    /// Two objects, one turned, scaled and moved, with a printer and changed settings.
    static func editedPlate(printer: PrinterRecord? = nil) async -> WorkspaceModel {
        let model = WorkspaceModel.test(printer: printer)
        await model.loadProfiles()
        model.addTestCube()
        model.editor.add([ImportedObject(name: "Bracket", mesh: .box(size: [60, 20, 35]))])
        model.markClean()
        let bracket = model.editor.plate.objects[1]
        var t = bracket.transform
        t.eulerDegrees = [0, 0, 37.5]
        t.scale = [1.25, 1.25, 0.8]
        t.position += [12.3456789, -4.5, 0]
        model.editor.setTransform(bracket.id, t)
        model.settings.layerHeight = 0.12
        model.settings.supports = .tree
        return model
    }

    @Test("Closing asks only when the plate changed since it was opened or kept")
    func unsavedChanges() async {
        let model = WorkspaceModel.test()
        #expect(!model.hasUnsavedChanges)  // nothing on the plate
        model.addTestCube()
        model.markClean()
        #expect(!model.hasUnsavedChanges)  // opened with a cube, untouched
        model.editor.duplicate(model.editor.plate.objects[0].id)
        #expect(model.hasUnsavedChanges)
        model.markClean()
        model.settings.infillDensity = 40
        #expect(model.hasUnsavedChanges)
    }

    @Test("A plate sliced into its project closes without asking")
    func savedIntoProject() async throws {
        let root = URL.temporaryDirectory.appending(path: "KeptProject-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let modelFile = root.appending(path: "Bracket/v1/bracket.stl")
        try FileManager.default.createDirectory(at: modelFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        let destination = SliceDestination(location: .onThisDevice(root), modelFile: modelFile)
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: SlicingTests.orcaLike), printer: SlicingTests.record(model: "Ender-3 Pro"),
                                        destination: destination, checker: FakeChecker(findings: []))
        await model.loadProfiles()
        model.markClean()
        model.addTestCube()
        #expect(model.hasUnsavedChanges)
        model.startSlice()
        await model.waitForSlice()
        #expect(model.savedFolder != nil)
        #expect(!model.hasUnsavedChanges)
    }

    @Test("Keep then restore gives back the same plate: objects, transforms, printer, profiles, settings")
    func roundTrip() async throws {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let printer = SlicingTests.record(model: "Ender-3 Pro")
        let model = await Self.editedPlate(printer: printer)
        #expect(model.hasUnsavedChanges)

        let kept = try await store.keep(model)
        #expect(!model.hasUnsavedChanges)
        #expect(model.keptID == kept.id)
        let dir = store.directory(for: kept)
        for file in [KeptPlates.modelFile, KeptPlates.recordFile, KeptPlates.thumbnailFile] {
            #expect(FileManager.default.fileExists(atPath: dir.appending(path: file).path), "\(file)")
        }
        #expect(kept.objectCount == 2)
        #expect(kept.printerName == "Ender")

        // A fresh store reads what's on disk.
        let reread = KeptPlates(folder: store.folder)
        let plate = try #require(reread.plates.first)
        #expect(plate == kept)
        let restored = try await reread.restore(plate, printers: [printer], slicer: StandInSlicer(stageDelay: .zero),
                                                activity: SliceActivity(isEnabled: false))
        #expect(restored.title == model.title)
        #expect(restored.printer?.id == printer.id)
        #expect(restored.settings == model.settings)
        #expect(restored.keptID == kept.id)
        #expect(!restored.hasUnsavedChanges)
        await restored.loadProfiles()
        #expect(restored.selection == model.selection)
        #expect(restored.editor.plate.machine == model.editor.plate.machine)

        let before = model.editor.plate.objects, after = restored.editor.plate.objects
        #expect(after.count == before.count)
        for (a, b) in zip(before, after) {
            #expect(a.id == b.id)
            #expect(a.name == b.name)
            #expect(a.transform == b.transform)
            #expect(a.mesh.triangleCount == b.mesh.triangleCount)
            #expect(simd_distance(a.worldBounds.min, b.worldBounds.min) < 1e-3)
            #expect(simd_distance(a.worldBounds.max, b.worldBounds.max) < 1e-3)
        }
    }

    /// A tetrahedron's four faces, then one facet with two corners at the same point: no area.
    static let stlWithAFlatFacet = """
    solid flat
    facet normal 0 0 -1
    outer loop
    vertex 0 0 0
    vertex 0 10 0
    vertex 10 0 0
    endloop
    endfacet
    facet normal 0 -1 0
    outer loop
    vertex 0 0 0
    vertex 10 0 0
    vertex 0 0 10
    endloop
    endfacet
    facet normal -1 0 0
    outer loop
    vertex 0 0 0
    vertex 0 0 10
    vertex 0 10 0
    endloop
    endfacet
    facet normal 1 1 1
    outer loop
    vertex 10 0 0
    vertex 0 10 0
    vertex 0 0 10
    endloop
    endfacet
    facet normal 0 0 0
    outer loop
    vertex 10 0 0
    vertex 10 0 0
    vertex 0 10 0
    endloop
    endfacet
    endsolid flat
    """

    /// The same tetrahedron with a fifth triangle that uses a vertex twice: what reading a 3MF
    /// MeshKit wrote (an older kept plate, a scan's 3MF) can put on a plate.
    static let tetrahedronWithARepeatedVertex = TriangleMesh(
        positions: [[0, 0, 0], [10, 0, 0], [0, 10, 0], [0, 0, 10]],
        indices: [0, 2, 1, 0, 1, 3, 0, 3, 2, 1, 2, 3, 1, 1, 2])

    /// Keeps a plate holding `objects` and restores it.
    static func keepAndRestore(_ objects: [ImportedObject]) async throws -> (kept: [PlateObject], restored: [PlateObject]) {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let model = WorkspaceModel.test()
        model.editor.add(objects)
        let kept = try await store.keep(model)
        let restored = try await store.restore(kept, printers: [], slicer: StandInSlicer(stageDelay: .zero),
                                               activity: SliceActivity(isEnabled: false))
        return (model.editor.plate.objects, restored.editor.plate.objects)
    }

    /// Sampo3D's STL reader gives each facet its own three corners, so a facet with no area
    /// keeps them apart: it's written and read back like any other.
    @Test("A plate with an STL whose facet has no area is kept and restores whole")
    func stlWithAFlatFacet() async throws {
        let objects = try MeshImport.read(Data(Self.stlWithAFlatFacet.utf8), fileExtension: "stl", name: "Flat")
        let (kept, restored) = try await Self.keepAndRestore(objects)
        #expect(kept.first?.mesh.triangleCount == 5)
        #expect(restored.first?.mesh.triangleCount == 5)
        #expect(simd_distance(try #require(kept.first).worldBounds.max, try #require(restored.first).worldBounds.max) < 1e-3)
    }

    /// Sampo3D's 3MF writer refuses a triangle that uses a vertex twice; it has no area, so the
    /// kept plate leaves it out and keeps the rest (Ruling on h3ckman/forge-ios#377).
    @Test("A plate with a triangle that repeats a vertex is kept without it")
    func repeatedVertexIsLeftOut() async throws {
        let (kept, restored) = try await Self.keepAndRestore([ImportedObject(name: "Tetra", mesh: Self.tetrahedronWithARepeatedVertex)])
        let indices = try #require(kept.first?.mesh.indices)
        #expect(stride(from: 0, to: indices.count, by: 3).contains { indices[$0] == indices[$0 + 1] })
        #expect(restored.first?.mesh.triangleCount == 4)
        #expect(simd_distance(try #require(kept.first).worldBounds.max, try #require(restored.first).worldBounds.max) < 1e-3)
    }

    @Test("The kept 3MF places every object for other apps too")
    func threeMFOpensElsewhere() async throws {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let model = await Self.editedPlate()
        let kept = try await store.keep(model)
        let file = store.directory(for: kept).appending(path: KeptPlates.modelFile)
        let imported = try MeshImport.read(contentsOf: file)
        #expect(imported.count == 2)
        for (object, read) in zip(model.editor.plate.objects, imported) {
            #expect(simd_distance(object.worldBounds.center, try #require(read.placement)) < 1e-3)
        }
        #expect(ThreeMFThumbnail.embedded(contentsOf: file) != nil)
    }

    @Test("Keeping a reopened plate again replaces it rather than adding another")
    func keepAgainReplaces() async throws {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let model = await Self.editedPlate()
        let first = try await store.keep(model, at: .now.addingTimeInterval(-60))
        let restored = try await store.restore(first, printers: [], slicer: StandInSlicer(stageDelay: .zero),
                                               activity: SliceActivity(isEnabled: false))
        restored.editor.remove(restored.editor.plate.objects[0].id)
        #expect(restored.hasUnsavedChanges)
        let second = try await store.keep(restored)
        #expect(second.id == first.id)
        #expect(store.plates.count == 1)
        #expect(store.plates[0].objectCount == 1)
        #expect(KeptPlates(folder: store.folder).plates.map(\.objectCount) == [1])
    }

    @Test("Several kept plates, newest first")
    func ordering() async throws {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let base = Date(timeIntervalSince1970: 1_800_000_000)
        for (title, offset) in [("Middle", 60.0), ("Oldest", 0), ("Newest", 120)] {
            let model = WorkspaceModel(title: title, slicer: StandInSlicer(stageDelay: .zero), activity: SliceActivity(isEnabled: false))
            model.addTestCube()
            try await store.keep(model, at: base.addingTimeInterval(offset))
        }
        #expect(store.plates.map(\.title) == ["Newest", "Middle", "Oldest"])
        #expect(KeptPlates(folder: store.folder).plates.map(\.title) == ["Newest", "Middle", "Oldest"])
    }

    @Test("Discard removes the plate and its files")
    func discard() async throws {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let model = await Self.editedPlate()
        let kept = try await store.keep(model)
        store.discard(kept)
        #expect(store.plates.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: store.directory(for: kept).path))
        #expect(KeptPlates(folder: store.folder).plates.isEmpty)
    }

    @Test("A kept plate with a missing 3MF says it's damaged")
    func damaged() async throws {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let kept = try await store.keep(await Self.editedPlate())
        try FileManager.default.removeItem(at: store.directory(for: kept).appending(path: KeptPlates.modelFile))
        await #expect(throws: (any Error).self) {
            _ = try await store.restore(kept, printers: [], slicer: StandInSlicer(stageDelay: .zero),
                                        activity: SliceActivity(isEnabled: false))
        }
    }
}

/// *Keep this plate?* over the Workspace, and *Continue* (`docs/ui/snapshot-tests.md`).
@Suite("Kept plate snapshots", .serialized) @MainActor struct KeptPlateSnapshotTests {
    @Test(arguments: Snapshot.Layout.screen)
    func keepPrompt(_ layout: Snapshot.Layout) async throws {
        let model = await KeptPlatesTests.editedPlate()
        let image = try await AppSnapshot.render(WorkspaceView(model: model, drawsCanvas: false, askingToKeep: true), in: layout)
        try Snapshot.assert(image, named: "keep-plate-\(layout.name)")
    }

    @Test(arguments: Snapshot.Layout.screen)
    func continueSection(_ layout: Snapshot.Layout) async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        for (title, minutes) in [("Bracket test", 26 * 60.0), ("Plate", 5.0)] {
            let model = await KeptPlatesTests.editedPlate()
            let kept = WorkspaceModel(title: title, plate: model.editor.plate, slicer: StandInSlicer(stageDelay: .zero),
                                      activity: SliceActivity(isEnabled: false))
            try await store.keep(kept, at: .now.addingTimeInterval(-minutes * 60))
        }
        let view = NavigationStack {
            ScrollView {
                ContinueSection(store: store)
                    .padding(Tokens.Spacing.l)
            }
            .navigationTitle("Library")
        }
        let image = try await AppSnapshot.render(view, in: layout)
        try Snapshot.assert(image, named: "continue-\(layout.name)")
    }
}
