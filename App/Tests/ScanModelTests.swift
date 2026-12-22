// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import Foundation
import ProjectFormat
import Sampo3DFormats
import Sampo3DGeometry
import SwiftUI
import Testing
import simd
@testable import Forge

/// Make a model from a scan, with the sample scan (no reconstruction in the Simulator).
@Suite("Make a model") @MainActor struct ScanModelTests {
    @Test("The sample scan is prepared watertight with the base suggested at the tabletop")
    func prepared() async throws {
        let session = ScanModelSession.sample()
        await session.settled()
        #expect(session.phase == .ready)
        let result = try #require(session.result)
        #expect(session.resultHealth?.isWatertight == true)
        // The 0.4 mm slab goes; the cut sits just above it.
        #expect(session.suggestedCutHeight > 0.4 && session.suggestedCutHeight < 1.5)
        let bounds = try #require(result.bounds)
        #expect(abs(bounds.min.z) < 1e-4)  // millimeters in Float, as Sampo3D keeps them
        #expect(try #require(result.size).x < 45)  // the 60 mm slab is gone
    }

    @Test("Matching a measured dimension scales evenly; the recipe records it")
    func scalesToDimension() async throws {
        let session = ScanModelSession.sample()
        let width = try #require(session.dimensions.first { $0.best?.valueMM == 42.1 })
        session.sizeTarget = .dimension(width.id)
        session.sizeAxis = .x
        await session.settled()
        let result = try #require(session.result)
        #expect(abs(Double(try #require(result.size).x) - 42.1) < 1e-4)  // Float millimeters
        guard case .scale(_, let reference)? = session.scan?.operations(session.choices).first(where: { $0.name == "scale" }) else {
            Issue.record("No scale step")
            return
        }
        #expect(reference?.dimension == width.id && reference?.source == "lidar")
    }

    @Test("Use this model saves STL, 3MF and recipe in v1 of a new project")
    func saves() async throws {
        let session = ScanModelSession.sample()
        session.sizeTarget = .typed(50)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("scan-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let saved = try await session.save(to: .onThisDevice(root), application: "Forge test")
        let v1 = saved.project.appendingPathComponent("v1")
        let files = try FileManager.default.contentsOfDirectory(atPath: v1.path).sorted()
        #expect(files.count == 3)
        #expect(files.contains { $0.hasSuffix(".stl") } && files.contains { $0.hasSuffix(".3mf") } && files.contains { $0.hasSuffix(".recipe.json") })
        let stl = try ViewportMesh(contentsOf: saved.model)
        let mesh = try await stl.repaired().mesh
        #expect(abs(Double(try #require(mesh.size).x) - 50) < 0.01)
        // The 3MF holds the same triangles as the STL.
        let threeMF = try #require(files.first { $0.hasSuffix(".3mf") })
        #expect(try ViewportMesh(contentsOf: v1.appendingPathComponent(threeMF)).triangleCount == stl.triangleCount)
        let recipeFile = try #require(files.first { $0.hasSuffix(".recipe.json") })
        let recipe = try MeshRecipe(json: Data(contentsOf: v1.appendingPathComponent(recipeFile)))
        #expect(recipe.source.file.hasPrefix("captures/") && recipe.source.file.hasSuffix("model.usdz"))
        #expect(recipe.outputs.allSatisfy { FileManager.default.fileExists(atPath: saved.project.appendingPathComponent($0).path) })
        #expect(FileManager.default.fileExists(atPath: saved.project.appendingPathComponent("forge.json").path))
    }

    /// The saved recipe, replayed by the core on the scan as read, rebuilds the saved model: the
    /// model is made by the same steps the recipe records.
    @Test("Replaying the saved recipe on the scan gives the saved model")
    func recipeRebuildsTheModel() async throws {
        let session = ScanModelSession.sample()
        session.sizeTarget = .typed(50)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("scan-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let saved = try await session.save(to: .onThisDevice(root), application: "Forge test")
        let folder = saved.model.deletingLastPathComponent()
        let recipeFile = try #require(try FileManager.default.contentsOfDirectory(atPath: folder.path).first { $0.hasSuffix(".recipe.json") })
        let recipe = try MeshRecipe(json: Data(contentsOf: folder.appendingPathComponent(recipeFile)))
        #expect(recipe.operations.map(\.name) == ["convertUnits", "repair", "planeCut", "repair", "scale", "centerOnBed"])
        let replayed = try await recipe.apply(to: ScanModelSession.sampleScan())
        let model = try ViewportMesh(contentsOf: saved.model)
        #expect(replayed.triangleCount == model.triangleCount)
        let (a, b) = (try #require(replayed.bounds), try #require(model.bounds))
        #expect(simd_distance(SIMD3<Double>(a.min), SIMD3<Double>(b.min)) < 1e-4)
        #expect(simd_distance(SIMD3<Double>(a.max), SIMD3<Double>(b.max)) < 1e-4)
    }

    /// The same when the preparation decimates: the steps called one by one and the recipe
    /// replayed on the scan give the same mesh.
    @Test("A decimated scan's recipe rebuilds it too")
    func decimatedRecipeRebuildsTheModel() async throws {
        let source = ScanModelSession.sampleScan()
        let scan = try await PrintableScan.prepare(source, units: .objectCapture, triangleBudget: 1_000)
        #expect(scan.preparation.map(\.name) == ["convertUnits", "repair", "decimate"])
        let (model, _, choices) = try await scan.finished(cut: .horizontal(z: 1), cutIsSuggested: false, size: nil)
        let recipe = MeshRecipe(source: .init(file: "captures/test/model.usdz", capture: "objectCapture", detail: "reduced", reconstructedOn: "device"),
                                operations: scan.operations(choices), provenance: .init(title: "Knob", application: "Forge test", source: "test"))
        let replayed = try await recipe.apply(to: source)
        #expect(replayed.triangleCount == model.triangleCount)
        let (a, b) = (try #require(replayed.bounds), try #require(model.bounds))
        #expect(simd_distance(SIMD3<Double>(a.min), SIMD3<Double>(b.min)) < 1e-4)
        #expect(simd_distance(SIMD3<Double>(a.max), SIMD3<Double>(b.max)) < 1e-4)
    }

    /// A recipe saved before Sampo3D's core made the scans (by MeshKit, format 1) still reads,
    /// so an older project's scan can be made again.
    @Test("A recipe MeshKit wrote reads as Sampo3D's")
    func olderRecipeReads() throws {
        let json = #"""
        {"format": 1, "outputs": ["v1/Knob.stl", "v1/Knob.3mf"],
         "provenance": {"application": "Thingforge 0.9", "created": "2026-12-12T10:00:00Z", "source": "Object Capture scan", "title": "Knob"},
         "source": {"capture": "objectCapture", "detail": "reduced", "file": "captures/2026-12-12T0958/model.usdz", "reconstructedOn": "device"},
         "operations": [
          {"op": "convertUnits", "units": {"metersPerUnit": 1, "upAxis": "Y"}},
          {"op": "repair", "options": {"fillHoles": true, "minimumComponentShare": 0.01, "weldTolerance": 0.001}},
          {"op": "planeCut", "plane": {"normal": [0, 0, 1], "point": [0, 0, 0.62]}, "suggested": true},
          {"op": "repair", "options": {"fillHoles": true, "minimumComponentShare": 0, "weldTolerance": 0.001}},
          {"op": "scale", "factor": 1.05, "reference": {"axis": "x", "source": "lidar", "targetMM": 42.1}},
          {"op": "centerOnBed"}]}
        """#
        let recipe = try MeshRecipe(json: Data(json.utf8))
        #expect(recipe.operations.map(\.name) == ["convertUnits", "repair", "planeCut", "repair", "scale", "centerOnBed"])
        guard case .convertUnits(let units) = recipe.operations[0] else { Issue.record("No conversion"); return }
        #expect(units == .objectCapture)
        #expect(recipe.source.file.hasSuffix("model.usdz"))
    }

    @Test("Asking the Mac writes request.json into the capture")
    func asksMac() throws {
        let capture = CaptureSession.sample()
        defer { capture.discardStaging() }
        let session = ScanModelSession(capture: capture, source: .photos)
        try session.askMacForDetail()
        let data = try Data(contentsOf: capture.stagedCaptureFolder.appendingPathComponent("request.json"))
        let request = try JSONDecoder.forge.decode(ReconstructionRequest.self, from: data)
        #expect(request.detail == .raw && request.images == "photos" && request.checkpoint == nil)
        #expect(session.macRequested)
    }

    @Test("Make a model is offered for Object Capture or twenty photos, not before")
    func offered() throws {
        let capture = CaptureSession()
        defer { capture.discardStaging() }
        #expect(capture.scanSource == nil)
        for _ in 0..<CaptureSession.minimumPhotosForModel { try capture.addPhoto(Data([0])) }
        #expect(capture.scanSource == .photos)
        capture.objectCaptureFinished()
        #expect(capture.scanSource == .mixed)  // the photos join the walk-around
    }
}

/// Photos from Photos or Files and Object Capture's images are one capture.
@Suite("Photos and coverage") @MainActor struct ScanPhotosTests {
    @Test("Imported photos keep their format and merge with Object Capture's images")
    func mixed() throws {
        let capture = CaptureSession()
        defer { capture.discardStaging() }
        let folders = try capture.prepareObjectCapture()
        for i in 1...3 { try Data([UInt8(i)]).write(to: folders.images.appendingPathComponent("IMG_\(i).HEIC")) }
        capture.objectCaptureFinished()
        #expect(capture.scanSource == .objectCapture)
        try capture.addPhoto(Data([9]), fileExtension: "JPG")
        try capture.addPhoto(Data([8]))
        #expect(capture.record.photos.map(\.file) == ["photos/photo-001.jpg", "photos/photo-002.heic"])
        #expect(capture.scanSource == .mixed)

        let session = ScanModelSession(capture: capture, source: .mixed)
        #expect(session.imageCount == 5)
        let input = try session.inputFolder()
        let files = try FileManager.default.contentsOfDirectory(atPath: input.path).sorted()
        #expect(files == ["images-IMG_1.HEIC", "images-IMG_2.HEIC", "images-IMG_3.HEIC", "photos-photo-001.jpg", "photos-photo-002.heic"])
        // Linked, not moved: the capture's own folders are untouched.
        #expect(FileManager.default.fileExists(atPath: folders.images.appendingPathComponent("IMG_1.HEIC").path))
    }

    @Test("A coverage prompt counts down as photos come and then goes")
    func promptCountsDown() {
        let capture = CaptureSession()
        capture.coveragePrompt = PhotoCoverage.Gap(side: .left, missing: 2)
        capture.photoTakenForPrompt()
        #expect(capture.coveragePrompt?.missing == 1)
        capture.photoTakenForPrompt()
        #expect(capture.coveragePrompt == nil)
    }
}

/// Make a model (forge D-25): at every class, since it branches at each (side by side from
/// expanded and in compact height, a wider column at large, a taller viewer at medium).
/// References in `Snapshots/scan-*.png`.
@Suite("Make a model snapshots", .serialized) @MainActor struct ScanModelSnapshotTests {
    @Test(arguments: Snapshot.Layout.every)
    func ready(_ c: Snapshot.Layout) async throws {
        let session = ScanModelSession.sample()
        await session.settled()
        let view = ScanModelView(session: session, onUse: { _ in }, onClose: {})
        let image = try await AppSnapshot.render(view, in: c)
        try Snapshot.assert(image, named: "scan-\(c.name)")
    }
}
