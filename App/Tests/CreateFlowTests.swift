// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore
import Testing
@testable import Forge

@Suite("Create: the flow the home, the typing page and the camera share") @MainActor
struct CreateFlowTests {
    /// A projects folder of its own, removed by the caller.
    static func location() throws -> (ProjectLocation, URL) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("create-flow-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return (.onThisDevice(root), root)
    }

    /// A block with every size it needs, so Make It can build it.
    static func readyBlock() -> CaptureSession {
        let session = CaptureSession()
        session.description = "A block"
        session.addTyped(20, label: "", prompt: .width)
        session.addTyped(30, label: "", prompt: .depth)
        session.addTyped(10, label: "", prompt: .height)
        return session
    }

    @Test("One draft is shared by the typing page and the camera")
    func oneSessionAcrossPages() {
        let flow = CreateFlow()
        let draft = flow.session
        draft.description = "A spacer"
        flow.showTyping()
        #expect(flow.path == [.typing])
        flow.openCamera(.scan, zoomSource: CreateCameraRequest.scanSource)
        #expect(flow.camera?.goal == .scan)
        #expect(flow.camera?.zoomSource == CreateCameraRequest.scanSource)
        #expect(flow.session === draft)
        #expect(draft.goal == .scan)
        // The camera's Type: the cover closes and the typing page shows once, on the same draft.
        flow.showTyping()
        #expect(flow.camera == nil)
        #expect(flow.path == [.typing])
        #expect(flow.session === draft)
        #expect(draft.description == "A spacer")
    }

    /// A draft the camera left on Scan asked for 20 photos, whatever sizes were typed.
    @Test("Make a Part after looking at Scan makes a part, not a scan")
    func makeAPartAfterScan() {
        let flow = CreateFlow(session: Self.readyBlock())
        flow.openCamera(.scan, zoomSource: nil)
        flow.camera = nil
        flow.makeAPart()
        #expect(flow.path == [.typing])
        #expect(flow.session.goal == .part)
        #expect(flow.canBuild)
        #expect(flow.session.partPlan.isReady)
    }

    @Test("Describe It after looking at Scan describes a part")
    func describeItAfterScan() {
        let flow = CreateFlow()
        flow.openCamera(.scan, zoomSource: nil)
        flow.camera = nil
        flow.describe("A round holder")
        #expect(flow.path == [.typing])
        #expect(flow.session.description == "A round holder")
        #expect(flow.session.goal == .part)
    }

    @Test("Continuing a draft that has sizes and no scan photos makes a part")
    func continueAfterScan() {
        let flow = CreateFlow(session: Self.readyBlock())
        flow.openCamera(.scan, zoomSource: nil)
        flow.showTyping()
        #expect(flow.session.goal == .part)
        #expect(flow.canBuild)
    }

    /// The camera's X only closes it, and the page under it came back as a scan with nothing scanned.
    @Test("Closing the camera over the typing page, after a look at Scan, leaves a part")
    func closeAfterScan() {
        let flow = CreateFlow(session: Self.readyBlock())
        flow.path = [.typing]
        flow.openCamera(.part, zoomSource: nil)
        flow.session.goal = .scan
        flow.camera = nil
        #expect(flow.session.goal == .part)
        #expect(flow.canBuild)
    }

    @Test("Closing the camera right after a scan's first photo leaves a scan")
    func closeWhileAPhotoIsTaken() async throws {
        let flow = CreateFlow()
        flow.openCamera(.scan, zoomSource: nil)
        let controller = CameraController(session: flow.session, camera: CameraControllerTests.photoCamera())
        await controller.start()
        controller.takePhoto()
        flow.camera = nil
        #expect(flow.session.goal == .scan)
    }

    @Test("A scan that has its photos stays a scan on the typing page")
    func scanWithPhotosStays() {
        let flow = CreateFlow(session: CaptureSession(record: CaptureRecord(photos: [CapturePhoto(file: "photos/1.heic", taken: .distantPast)])))
        flow.openCamera(.scan, zoomSource: nil)
        flow.showTyping()
        #expect(flow.session.goal == .scan)
    }

    @Test("A scan whose photos are still arriving stays a scan on the typing page")
    func scanWithPhotosArrivingStays() async {
        let flow = CreateFlow()
        flow.openCamera(.scan, zoomSource: nil)
        let (gate, open) = AsyncStream.makeStream(of: Void.self)
        let importing = Task { await flow.session.importPhotos(count: 1) { _ in for await _ in gate {}; return nil } }
        while flow.session.photosBeingAdded == 0 { await Task.yield() }
        flow.showTyping()
        #expect(flow.session.goal == .scan)
        open.finish()
        _ = await importing.value
    }

    @Test("Save Draft writes a project and starts a fresh draft")
    func saveDraft() async throws {
        let (location, root) = try Self.location()
        defer { try? FileManager.default.removeItem(at: root) }
        let flow = CreateFlow()
        let draft = flow.session
        draft.description = "A holder for pens"
        draft.addTyped(40, label: "", prompt: .holdsWidth)
        await flow.save(to: location)
        #expect(flow.errorMessage == nil)
        let saved = try #require(flow.savedProject)
        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent(saved).path))
        #expect(flow.session !== draft)
        #expect(flow.session.isEmpty)
        #expect(!flow.isSaving)
    }

    @Test("Save Draft does nothing on an empty draft")
    func saveEmptyDraft() async throws {
        let (location, root) = try Self.location()
        defer { try? FileManager.default.removeItem(at: root) }
        let flow = CreateFlow()
        let draft = flow.session
        await flow.save(to: location)
        #expect(flow.savedProject == nil)
        #expect(flow.session === draft)
    }

    @Test("Make It builds a ready part, saves it and opens it on the plate")
    func makeItBuilds() async throws {
        let (location, root) = try Self.location()
        defer { try? FileManager.default.removeItem(at: root) }
        let flow = CreateFlow(session: Self.readyBlock())
        var opened: [WorkspaceSession] = []
        await flow.makeIt(to: location, openWorkspace: OpenWorkspaceAction { opened.append($0) })
        #expect(flow.errorMessage == nil)
        #expect(opened.count == 1)
        #expect(opened.first?.model.editor.plate.objects.count == 1)
        #expect(flow.session.isEmpty)
        #expect(!flow.isMaking)
    }

    @Test("Make It on a part that isn't ready shows the typing page")
    func makeItNotReady() async throws {
        let (location, root) = try Self.location()
        defer { try? FileManager.default.removeItem(at: root) }
        let flow = CreateFlow()
        flow.session.description = "A block"
        flow.openCamera(.part, zoomSource: nil)
        var opened = 0
        await flow.makeIt(to: location, openWorkspace: OpenWorkspaceAction { _ in opened += 1 })
        #expect(opened == 0)
        #expect(flow.camera == nil)
        #expect(flow.path == [.typing])
    }

    @Test("A plate asked for over the camera opens once the camera has gone")
    func plateWaitsForTheCover() async throws {
        let (location, root) = try Self.location()
        defer { try? FileManager.default.removeItem(at: root) }
        let flow = CreateFlow(session: Self.readyBlock())
        flow.openCamera(.part, zoomSource: CreateCameraRequest.partSource)
        var opened = 0
        let open = OpenWorkspaceAction { _ in opened += 1 }
        await flow.makeIt(to: location, openWorkspace: open)
        #expect(flow.camera == nil)
        #expect(opened == 0)
        flow.coverDismissed(with: open)
        #expect(opened == 1)
        flow.coverDismissed(with: open)
        #expect(opened == 1)
    }

    @Test("Open Create on the Camera opens it once per launch, without a zoom")
    func opensOnArrivalOnce() {
        let off = CreateFlow()
        off.openCameraOnArrival(settingIsOn: false)
        #expect(off.camera == nil)

        let flow = CreateFlow()
        flow.openCameraOnArrival(settingIsOn: true)
        #expect(flow.camera?.goal == .part)
        #expect(flow.camera?.zoomSource == nil)
        flow.camera = nil
        flow.openCameraOnArrival(settingIsOn: true)
        #expect(flow.camera == nil)
    }

    @Test("The next draft keeps the AI tier")
    func freshDraftKeepsTier() async throws {
        let (location, root) = try Self.location()
        defer { try? FileManager.default.removeItem(at: root) }
        let flow = CreateFlow()
        flow.session.tier = AITier.none
        flow.session.description = "A box"
        await flow.save(to: location)
        #expect(flow.session.tier == AITier.none)
    }
}
