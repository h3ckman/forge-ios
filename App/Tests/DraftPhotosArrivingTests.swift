// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import Foundation
import ProjectFormat
import Testing
import UIKit
@testable import Forge

@Suite("Photos still arriving when a draft is saved or made (forge-ios#473)", .serialized, .timeLimit(.minutes(1))) @MainActor
struct DraftPhotosArrivingTests {
    private static var problem: String { DraftProblem.message(for: DraftProblem.Failure.photosArriving) }

    @Test("With 5 of 30 picked photos in, neither button saves; once they're all in, all 30 are saved", arguments: CaptureGoal.allCases)
    func pickedPhotos(_ goal: CaptureGoal) async throws {
        let (location, root) = try CreateFlowTests.location()
        defer { try? FileManager.default.removeItem(at: root) }
        let flow = CreateFlow(session: CreateFlowTests.readyBlock()), session = flow.session
        session.goal = goal
        let gate = PhotoImportTests.Gate(), photo = PhotoImportTests.jpeg()
        let importing = Task { await session.importPhotos(count: 30, maxDimension: nil) { index in
            await gate.wait(index)
            return photo
        } }
        for index in 0..<5 { await gate.open(index) }
        while !(await gate.isWaiting(5)) { await Task.yield() }
        #expect(session.record.photos.count == 5)

        var opened = 0
        #expect(flow.canBuild, "Make It has to be there to say why it can't yet")
        for save in [{ await flow.save(to: location) }, { await flow.makeIt(to: location, openWorkspace: OpenWorkspaceAction { _ in opened += 1 }) }] {
            await save()
            #expect(flow.problem?.message == Self.problem)
            flow.problem = nil
        }
        #expect(flow.session === session)
        #expect(flow.savedProject == nil)
        #expect(flow.scanToBuild == nil)
        #expect(opened == 0)
        #expect(!flow.isBusy)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)

        for index in 5..<30 { await gate.open(index) }
        #expect(await importing.value.isEmpty)
        await flow.save(to: location)
        #expect(flow.problem == nil)
        let project = root.appendingPathComponent(try #require(flow.savedProject))
        #expect(try FileManager.default.contentsOfDirectory(atPath: project.appendingPathComponent("\(session.captureFolder)/photos").path).count == 30)
        #expect(session.photosBeingAdded == 0)
    }

    @Test("A shot the camera hasn't handed over is waited for", arguments: CaptureGoal.allCases)
    func shot(_ goal: CaptureGoal) async throws {
        let (location, root) = try CreateFlowTests.location()
        defer { try? FileManager.default.removeItem(at: root) }
        let flow = CreateFlow(session: CreateFlowTests.readyBlock()), session = flow.session
        session.goal = goal
        for _ in 0..<CaptureSession.minimumPhotosForModel { try session.addPhoto(Data("a photo".utf8)) }
        let engine = SlowCameraEngine()
        let controller = CameraController(session: session, camera: LiveCamera(engine: engine))
        await controller.start()
        controller.takePhoto()
        while !engine.isTaking { await Task.yield() }

        await flow.save(to: location)
        #expect(flow.problem?.message == Self.problem)
        flow.problem = nil
        await flow.makeIt(to: location, openWorkspace: OpenWorkspaceAction { _ in })
        #expect(flow.problem?.message == Self.problem)
        flow.problem = nil
        #expect(flow.session === session)
        #expect(flow.scanToBuild == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)

        engine.handOver(Data("the shot".utf8))
        while session.photosBeingTaken > 0 { await Task.yield() }
        await flow.save(to: location)
        let project = root.appendingPathComponent(try #require(flow.savedProject))
        let shot = try #require(session.record.photos.last).file
        #expect(try Data(contentsOf: project.appendingPathComponent("\(session.captureFolder)/\(shot)")) == Data("the shot".utf8))
    }

    @Test("Use This Model waits for photos too")
    func useThisModel() async throws {
        let (location, root) = try CreateFlowTests.location()
        defer { try? FileManager.default.removeItem(at: root) }
        let session = CaptureSession()
        session.photosBeingTaken = 1
        let scan = ScanModelSession(capture: session, scan: ScanModelSession.sampleScan(), units: .objectCapture)
        await #expect(throws: DraftProblem.Failure.photosArriving) { try await scan.save(to: location, application: "Forge test") }
        #expect(!FileManager.default.fileExists(atPath: session.staging.appendingPathComponent("v1").path))
    }

    /// The camera goes on to another draft while a shot is on its way.
    @Test("A late shot joins the draft it was taken for")
    func lateShot() async throws {
        let engine = SlowCameraEngine()
        let first = CaptureSession(), second = CaptureSession()
        let controller = CameraController(session: first, camera: LiveCamera(engine: engine))
        await controller.start()
        controller.takePhoto()
        while !engine.isTaking { await Task.yield() }
        controller.session = second
        #expect(first.photosBeingTaken == 1)
        engine.handOver(Data("the shot".utf8))
        while first.photosBeingTaken > 0, second.photosBeingTaken == 0 { await Task.yield() }
        #expect(first.photosBeingTaken == 0)
        #expect(second.photosBeingTaken == 0)
        #expect(first.record.photos.count == 1)
        #expect(second.record.photos.isEmpty)
    }
}

extension DraftPhotosArrivingTests {
    enum Save: CaseIterable { case saveDraft, makeIt }

    /// A shot taken once the photos are counted would be in the camera's draft, not in the project.
    @Test("While a draft is saved or made, the camera takes no photo", arguments: Save.allCases)
    func noShotDuringASave(_ save: Save) async throws {
        let draft = try SavedDraftProject(), flow = CreateFlow()
        defer { draft.remove() }
        await draft.open(in: flow)
        let session = flow.session, engine = SlowCameraEngine()
        let controller = CameraController(session: session, camera: LiveCamera(engine: engine))
        await controller.start()
        #expect(!controller.isCovered(byAlert: false))
        let held = await HeldProject(draft.project)
        let saving = Task {
            switch save {
            case .saveDraft: await flow.save(to: draft.saveLocation)
            case .makeIt: await flow.makeIt(to: draft.saveLocation, openWorkspace: OpenWorkspaceAction { _ in })
            }
        }
        while !flow.isBusy { await Task.yield() }
        #expect(controller.isCovered(byAlert: false), "Camera Control and the volume buttons")
        controller.takePhoto()
        #expect(session.photosBeingTaken == 0)
        for _ in 0..<20 where engine.isTaking { engine.handOver(Data("the shot".utf8)); await Task.yield() }
        held.release()
        await saving.value
        #expect(flow.problem == nil)
        // The camera goes on to the next draft, as its page does.
        controller.session = flow.session
        #expect(!controller.isCovered(byAlert: false))
        #expect(try draft.savedRecord().photos.count == SavedDraftProject.record.photos.count)
    }

    @Test("After a save that fails, the camera takes photos for the draft again")
    func shotAfterAFailedSave() async throws {
        let draft = try SavedDraftProject(), flow = CreateFlow()
        defer { draft.remove() }
        await draft.open(in: flow)
        try FileManager.default.removeItem(at: draft.project)
        await flow.save(to: draft.saveLocation)
        #expect(flow.problem != nil)
        #expect(!flow.session.isBeingSaved)
    }
}

/// A camera whose photo comes only when the test hands it over.
@MainActor
private final class SlowCameraEngine: CameraEngine {
    let kind = CameraEngineKind.avFoundation
    var backend: CameraBackend { kind.backend }
    let canMeasure = false
    let needsCameraAccess = false
    var onReading: (@MainActor (CameraReading) -> Void)?
    private var shot: CheckedContinuation<EnginePhoto, Never>?
    var isTaking: Bool { shot != nil }

    func handOver(_ data: Data) {
        shot?.resume(returning: EnginePhoto(data: data))
        shot = nil
    }

    func start() async {}
    func stop() async {}
    func takePhoto() async throws -> EnginePhoto { await withCheckedContinuation { shot = $0 } }
    func depthPoint(at viewPoint: CGPoint) -> DepthPoint? { nil }
    func addMarker(at point: DepthPoint) {}
    func clearMarkers() {}
    func makePreviewView() -> UIView { UIView() }
}
