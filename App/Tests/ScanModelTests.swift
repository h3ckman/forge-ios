// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import Foundation
import MeshKit
import ProjectFormat
import SwiftUI
import Testing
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
        #expect(abs(result.bounds.min.z) < 1e-9)
        #expect(result.bounds.size.x < 45)  // the 60 mm slab is gone
    }

    @Test("Matching a measured dimension scales evenly; the recipe records it")
    func scalesToDimension() async throws {
        let session = ScanModelSession.sample()
        let width = try #require(session.dimensions.first { $0.best?.valueMM == 42.1 })
        session.sizeTarget = .dimension(width.id)
        session.sizeAxis = .x
        await session.settled()
        let result = try #require(session.result)
        #expect(abs(result.bounds.size.x - 42.1) < 1e-6)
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
        let mesh = try STLReader.mesh(from: Data(contentsOf: saved.model)).repaired().mesh
        #expect(abs(mesh.bounds.size.x - 50) < 0.01)
        let recipeFile = try #require(files.first { $0.hasSuffix(".recipe.json") })
        let recipe = try JSONDecoder.forge.decode(MeshRecipe.self, from: Data(contentsOf: v1.appendingPathComponent(recipeFile)))
        #expect(recipe.source.file.hasPrefix("captures/") && recipe.source.file.hasSuffix("model.usdz"))
        #expect(recipe.outputs.allSatisfy { FileManager.default.fileExists(atPath: saved.project.appendingPathComponent($0).path) })
        #expect(FileManager.default.fileExists(atPath: saved.project.appendingPathComponent("forge.json").path))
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

/// Make a model at every layout class (forge D-25); references in `Snapshots/scan-*.png`.
@Suite("Make a model snapshots", .serialized) @MainActor struct ScanModelSnapshotTests {
    @Test(arguments: WorkspaceSnapshotTests.cases.filter { !$0.sliced })
    func ready(_ c: WorkspaceSnapshotTests.Case) async throws {
        let session = ScanModelSession.sample()
        await session.settled()
        let view = ScanModelView(session: session, onUse: { _ in }, onClose: {})
            .environment(\.dynamicTypeSize, c.accessibilityText ? .accessibility3 : .large)
        let image = try await WorkspaceSnapshotTests.render(view, size: c.size, regular: c.regular)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "scan-\(c.name)")
    }

    /// Before building, after a coverage check: the ring and the sides to fill.
    @Test(arguments: WorkspaceSnapshotTests.cases.filter { !$0.sliced && ["compact", "expanded"].contains($0.name) })
    func start(_ c: WorkspaceSnapshotTests.Case) async throws {
        let view = ScanModelView(session: .sampleStart(), onUse: { _ in }, onClose: {})
        let image = try await WorkspaceSnapshotTests.render(view, size: c.size, regular: c.regular)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "scan-start-\(c.name)")
    }
}
