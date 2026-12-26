// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore
import Sampo3DGeometry
import SwiftUI
import Testing
import UIKit
@testable import Forge

@Suite("Continue: a draft saved to Library opens in Create (forge-ios#473)", .serialized) @MainActor
struct ContinueDraftTests {
    @Test("It opens on the typing page with everything it was saved with, and the project is only read")
    func opensWhole() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        let before = try draft.contents()
        let flow = CreateFlow(), router = AppRouter()
        flow.path = [.plates]
        await draft.open(in: flow, router: router)
        let session = flow.session
        #expect(router.tab == .create)
        #expect(flow.path == [.typing])
        #expect(session.description == "A block")
        #expect(session.goal == .part)
        #expect(session.record.dimensions == SavedDraftProject.record.dimensions)
        #expect(session.partShape == .block)
        #expect(session.aiValuesToReview.isEmpty)
        #expect(session.record.photos == SavedDraftProject.record.photos)
        #expect(session.record.objectCaptureImages == "images")
        for file in SavedDraftProject.files {
            #expect((try? Data(contentsOf: session.stagedCaptureFolder.appendingPathComponent(file))) == Data("project's \(file)".utf8), "\(file)")
        }
        #expect(!session.hasUnsavedChanges)
        #expect(try draft.contents() == before)
        // Create's first visit with Open Create on the Camera on: the draft shows, not the camera.
        flow.openCameraOnArrival(settingIsOn: true)
        #expect(flow.camera == nil)
    }

    /// Closing the camera turns a scan with nothing scanned into a part; opening a draft must not.
    @Test("A scan stays a scan")
    func scanStaysAScan() async throws {
        var record = SavedDraftProject.record
        record.goal = .scan
        let draft = try SavedDraftProject(record)
        defer { draft.remove() }
        let flow = CreateFlow()
        await draft.open(in: flow)
        #expect(flow.session.goal == .scan)
        #expect(flow.session.saved != nil)
    }

    @Test("Save Draft goes into the same project, under its old name, wherever new ones save")
    func saveDraft() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        let flow = CreateFlow()
        await draft.open(in: flow)
        let before = try draft.contents()
        flow.session.description = "A block for the shelf"
        flow.session.addTyped(12, label: "", prompt: .height)
        try flow.session.addPhoto(Data("new".utf8))
        #expect(flow.session.hasUnsavedChanges)
        let staging = flow.session.staging
        await flow.save(to: draft.saveLocation)

        #expect(flow.errorMessage == nil)
        #expect(flow.savedProject == "First Name")
        #expect(flow.session.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: staging.path))
        let record = try draft.savedRecord()
        #expect(record.id == SavedDraftProject.record.id)
        #expect(record.description == "A block for the shelf")
        #expect(record.photos.map(\.file) == ["photos/photo-001.heic", "photos/photo-002.jpg", "photos/photo-003.heic"])
        #expect(record.partShape == "block")
        let changes = try draft.changes(since: before)
        #expect(changes.changed == ["\(SavedDraftProject.folder)/capture.json"])
        #expect(changes.added == ["\(SavedDraftProject.folder)/photos/photo-003.heic"])
    }

    @Test("Make It puts the model in the same project's next version")
    func makeIt() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        try draft.write("the person's own", to: "v1/notes.txt")
        let flow = CreateFlow()
        await draft.open(in: flow)
        let before = try draft.contents()
        var opened: [WorkspaceSession] = []
        await flow.makeIt(to: draft.saveLocation, openWorkspace: OpenWorkspaceAction { opened.append($0) })
        #expect(flow.errorMessage == nil)
        #expect(opened.count == 1)
        #expect(flow.session.isEmpty)
        let changes = try draft.changes(since: before)
        #expect(changes.changed.isSubset(of: ["\(SavedDraftProject.folder)/capture.json"]))
        #expect(changes.added == ["v2", "v2/A block.stl", "v2/generator.json"])
    }

    @Test("What making gives names the project's own location, for its slices")
    func makeItLocation() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        let flow = CreateFlow()
        await draft.open(in: flow)
        let made = try await GeneratorMaker.make(flow.session.partPlan, from: flow.session, to: draft.saveLocation)
        #expect(made.saved.location == draft.location)
        #expect(made.saved.project == draft.project)
        #expect(FileManager.default.fileExists(atPath: made.saved.model.path))
    }

    @Test("A scan's Build Model saves into the same project")
    func buildModel() async throws {
        var record = SavedDraftProject.record
        record.goal = .scan
        let draft = try SavedDraftProject(record)
        defer { draft.remove() }
        let flow = CreateFlow()
        await draft.open(in: flow)
        let before = try draft.contents()
        let scan = ScanModelSession(capture: flow.session, scan: ScanModelSession.sampleScan(), units: .objectCapture)
        let saved = try await scan.save(to: draft.saveLocation, application: "Forge test")
        #expect(saved.location == draft.location)
        #expect(saved.project == draft.project)
        let changes = try draft.changes(since: before)
        #expect(changes.changed.isSubset(of: ["\(SavedDraftProject.folder)/capture.json"]))
        #expect(changes.added == ["v1", "v1/A block.stl", "v1/A block.3mf", "v1/A block.recipe.json"])
    }

    @Test("A second walk-around has folders of its own, and the first one's stay")
    func secondWalkAround() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        let flow = CreateFlow()
        await draft.open(in: flow)
        let before = try draft.contents()
        let session = flow.session
        // A cancelled one, then one that finishes: only this session's folders are cleared.
        let first = try session.prepareObjectCapture()
        try Data("cancelled".utf8).write(to: first.images.appendingPathComponent("IMG_0009.HEIC"))
        let folders = try session.prepareObjectCapture()
        #expect(folders.images.lastPathComponent == "images-2")
        #expect(folders.checkpoint.lastPathComponent == "checkpoint-2")
        #expect(FileManager.default.fileExists(atPath: session.stagedCaptureFolder.appendingPathComponent("images/IMG_0001.HEIC").path))
        try Data("second".utf8).write(to: folders.images.appendingPathComponent("IMG_0001.HEIC"))
        #expect(session.record.objectCaptureImages == "images")
        session.objectCaptureFinished()
        #expect(session.record.objectCaptureImages == "images-2")
        let input = try ScanModelSession(capture: session, source: .objectCapture).inputFolder()
        #expect(input.lastPathComponent == "images-2")

        await flow.save(to: draft.saveLocation)
        #expect(flow.errorMessage == nil)
        let changes = try draft.changes(since: before)
        #expect(changes.changed == ["\(SavedDraftProject.folder)/capture.json"])
        #expect(changes.added == Set(["images-2", "images-2/IMG_0001.HEIC", "checkpoint-2"].map { "\(SavedDraftProject.folder)/\($0)" }))
    }

    @Test("New files take names that aren't in the project, even ones its draft doesn't name")
    func freeNames() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        for path in ["photos/photo-003.jpg", "depth/photo-004.png", "request.json", "model_raw.usdz.part"] {
            try draft.write("someone's", to: "\(SavedDraftProject.folder)/\(path)")
        }
        let flow = CreateFlow()
        await draft.open(in: flow)
        let before = try draft.contents()
        try flow.session.addPhoto(Data("new".utf8))
        #expect(flow.session.record.photos.last?.file == "photos/photo-005.heic")
        try ScanModelSession(capture: flow.session, source: .mixed).askMacForDetail()
        await flow.save(to: draft.saveLocation)
        #expect(flow.errorMessage == nil)
        let changes = try draft.changes(since: before)
        #expect(changes.changed == ["\(SavedDraftProject.folder)/capture.json"])
        #expect(changes.added == Set(["photos/photo-005.heic", "request-2.json"].map { "\(SavedDraftProject.folder)/\($0)" }))
    }

    @Test("A save that can't be made says why, keeps the draft in Create and leaves the project as it was")
    func saveFails() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        let flow = CreateFlow()
        await draft.open(in: flow)
        flow.session.description = "Mine"
        var theirs = SavedDraftProject.record
        theirs.description = "Changed on the iPad"
        try draft.write(theirs)
        let before = try draft.contents()
        let session = flow.session
        await flow.save(to: draft.saveLocation)
        #expect(flow.errorMessage == DraftProblem.message(for: ProjectWriter.WriteError.changedElsewhere))
        #expect(flow.session === session)
        #expect(session.description == "Mine")
        #expect(FileManager.default.fileExists(atPath: session.photoURLs[0].path))
        #expect(!flow.isSaving)

        // Make It the same way, leaving nothing half made to be saved later.
        flow.errorMessage = nil
        var opened = 0
        await flow.makeIt(to: draft.saveLocation, openWorkspace: OpenWorkspaceAction { _ in opened += 1 })
        #expect(flow.errorMessage == DraftProblem.message(for: ProjectWriter.WriteError.changedElsewhere))
        #expect(opened == 0)
        #expect(flow.session === session)
        #expect(!FileManager.default.fileExists(atPath: session.staging.appendingPathComponent("v1").path))
        #expect(try draft.contents() == before)
    }

    /// The level is capped by this device's AI, which must not rewrite what another device chose.
    @Test("Continuing without AI keeps the draft's AI level")
    func keepsAILevel() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        let flow = CreateFlow()
        flow.session.tier = .none
        await draft.open(in: flow)
        #expect(flow.session.tier == .none)
        #expect(flow.session.aiAssistance == .off)
        #expect(!flow.session.hasUnsavedChanges)
        flow.session.description = "Changed"
        await flow.save(to: draft.saveLocation)
        #expect(try draft.savedRecord().aiAssistance == .help)
        #expect(try draft.savedRecord().description == "Changed")
    }

    @Test("A generator's editor still makes a project of its own, and the draft stays")
    func generatorStaysApart() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        let flow = CreateFlow()
        await draft.open(in: flow)
        let session = flow.session
        let before = try draft.contents()
        let (result, manifest) = try await session.partPlan.build(context: GeneratorContext())
        let saved = try await GeneratorMaker.save(result, manifest: manifest, name: "Test block", to: draft.saveLocation)
        #expect(saved.project.deletingLastPathComponent().lastPathComponent == "Elsewhere")
        #expect(flow.session === session)
        #expect(session.saved != nil)
        #expect(try draft.changes(since: before).added.allSatisfy { $0.hasPrefix("Elsewhere/") })
    }

    @Test("Each opening starts from an empty folder of its own")
    func stagingIsItsOwn() {
        let record = CaptureRecord(description: "A box")
        #expect(CaptureSession(record: record).staging != CaptureSession(record: record).staging)
    }

    @Test("A request to the Mac is a change that would be lost")
    func requestIsAChange() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        let flow = CreateFlow()
        await draft.open(in: flow)
        #expect(!flow.session.hasUnsavedChanges)
        try ScanModelSession(capture: flow.session, source: .mixed).askMacForDetail()
        #expect(flow.session.hasUnsavedChanges)
    }

    /// The page can be open on another draft, with a size half typed that neither has yet.
    @Test("What's in a field of the draft before never reaches the one that opens")
    func fieldsStartOver() async throws {
        var record = SavedDraftProject.record
        record.dimensions.removeFirst()
        let draft = try SavedDraftProject(record)
        defer { draft.remove() }
        let flow = CreateFlow()
        flow.session.description = "A block"
        flow.session.partShape = .block
        flow.path = [.typing]
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: CreateHomeView(keptPlates: .preview(), flow: flow).appStores())
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        try await Snapshot.frames(20)
        let field = try #require(Self.fields(in: window).first { $0.keyboardType == .decimalPad })
        #expect(field.becomeFirstResponder())
        try await Snapshot.frames(5)
        field.insertText("77")
        try await Snapshot.frames(5)

        let opener = LibraryDraftOpener(), router = AppRouter()
        await opener.open(draft.project, at: draft.location, in: flow, router: router)
        opener.discardFirst(in: flow, router: router)
        try #require(flow.session.saved != nil)
        try await Snapshot.frames(10)
        window.endEditing(true)
        try await Snapshot.frames(10)
        #expect(flow.session.record.dimensions == record.dimensions)
        #expect(!Self.fields(in: window).contains { $0.text == "77" })
    }

    private static func fields(in view: UIView) -> [UITextField] {
        ((view as? UITextField).map { [$0] } ?? []) + view.subviews.flatMap { fields(in: $0) }
    }
}
