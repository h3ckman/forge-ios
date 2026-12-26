// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore
import Testing
@testable import Forge

@Suite("Save as New Project: a continued draft whose own project can't take it (forge-ios#473)", .serialized, .timeLimit(.minutes(1))) @MainActor
struct SaveAsNewProjectTests {
    enum Reason: CaseIterable { case changedElsewhere, projectMissing }
    enum Way: CaseIterable { case saveDraft, makeIt }

    /// The draft open in a flow, its folder named for another day than its date.
    private func opened(_ record: CaptureRecord = moved) async throws -> (SavedDraftProject, CreateFlow) {
        let draft = try SavedDraftProject(record), flow = CreateFlow()
        await draft.open(in: flow)
        try #require(flow.session.saved != nil)
        return (draft, flow)
    }

    private static let moved: CaptureRecord = {
        var record = SavedDraftProject.record
        record.created += 3 * 86_400
        return record
    }()

    private func apply(_ reason: Reason, to draft: SavedDraftProject) throws {
        switch reason {
        case .changedElsewhere:
            var theirs = Self.moved
            theirs.description = "Changed on the iPad"
            try draft.write(theirs)
        case .projectMissing:
            try FileManager.default.removeItem(at: draft.project)
        }
    }

    private func files(in folder: URL) throws -> Set<String> {
        Set(try FileManager.default.subpathsOfDirectory(atPath: folder.path).filter {
            var isFolder: ObjCBool = false
            FileManager.default.fileExists(atPath: folder.appendingPathComponent($0).path, isDirectory: &isFolder)
            return !isFolder.boolValue
        })
    }

    @Test("Save Draft and Make It offer it, and it saves everything the draft has as a new project",
          arguments: Reason.allCases, Way.allCases)
    func savesEverything(_ reason: Reason, _ way: Way) async throws {
        let (draft, flow) = try await opened()
        defer { draft.remove() }
        let session = flow.session
        session.description = "A block for the shelf"
        session.addTyped(12, label: "", prompt: .height)
        try session.addPhoto(Data("new".utf8))
        let dimensions = session.record.dimensions
        try apply(reason, to: draft)
        let before = try draft.contents()
        var plates: [WorkspaceSession] = []
        let open = OpenWorkspaceAction { plates.append($0) }

        switch way {
        case .saveDraft: await flow.save(to: draft.saveLocation)
        case .makeIt: await flow.makeIt(to: draft.saveLocation, openWorkspace: open)
        }
        #expect(flow.problem?.offersNewProject == true)
        #expect(flow.session === session)
        #expect(try draft.contents() == before)

        flow.problem = nil
        await flow.saveAsNewProject(to: draft.saveLocation, openWorkspace: open)
        #expect(flow.problem == nil)
        #expect(flow.session !== session)
        #expect(flow.session.isEmpty)
        #expect(plates.count == (way == .makeIt ? 1 : 0))

        let project = draft.elsewhere.appendingPathComponent("A block for the shelf")
        let capture = project.appendingPathComponent(SavedDraftProject.folder)
        var expected = Set((SavedDraftProject.files + ["photos/photo-003.heic", "capture.json"]).map { "\(SavedDraftProject.folder)/\($0)" } + ["forge.json"])
        if way == .makeIt { expected.formUnion(["v1/A block for the shelf.stl", "v1/generator.json"]) }
        #expect(try files(in: project) == expected)
        for file in SavedDraftProject.files {
            #expect(try Data(contentsOf: capture.appendingPathComponent(file)) == Data("project's \(file)".utf8), "\(file)")
        }
        let record = try JSONDecoder.forge.decode(CaptureRecord.self, from: Data(contentsOf: capture.appendingPathComponent("capture.json")))
        #expect(record.description == "A block for the shelf")
        #expect(try JSONEncoder.forge.encode(record.dimensions) == JSONEncoder.forge.encode(dimensions))
        #expect(record.photos.count == 3)
        #expect(record.photos.first?.depth == SavedDraftProject.record.photos.first?.depth)
        #expect(record.objectCaptureImages == "images")
        #expect(record.partShape == "block")
        let forge = try JSONDecoder.forge.decode(ForgeProjectFile.self, from: Data(contentsOf: project.appendingPathComponent("forge.json")))
        #expect(forge.captures == [SavedDraftProject.folder])
        // The one it came from is as it was.
        for (path, data) in before { #expect(try draft.contents()[path] == data, "\(path)") }
        #expect(try draft.contents().keys.filter { before[$0] == nil }.allSatisfy { $0.hasPrefix("Elsewhere/") })
    }

    @Test("The new project's draft opens with Continue and saves into the new project")
    func belongsToTheNewOne() async throws {
        let (draft, flow) = try await opened()
        defer { draft.remove() }
        try apply(.changedElsewhere, to: draft)
        flow.session.description = "Mine"
        await flow.save(to: draft.saveLocation)
        flow.problem = nil
        await flow.saveAsNewProject(to: draft.saveLocation, openWorkspace: OpenWorkspaceAction { _ in })
        let project = draft.elsewhere.appendingPathComponent("Mine")
        let before = try draft.contents()
        await LibraryDraftOpener().open(project, at: draft.saveLocation, in: flow, router: AppRouter())
        #expect(flow.session.saved?.project == project)
        flow.session.description = "Mine again"
        await flow.save(to: draft.location)
        #expect(flow.problem == nil)
        #expect(try draft.changes(since: before).changed == ["Elsewhere/Mine/\(SavedDraftProject.folder)/capture.json"])
    }

    @Test("Make It as a new project slices into the new one")
    func platesPointAtTheNewOne() async throws {
        let (draft, flow) = try await opened()
        defer { draft.remove() }
        try apply(.projectMissing, to: draft)
        let session = flow.session
        session.startNewProject()
        let made = try await GeneratorMaker.make(session.partPlan, from: session, to: draft.saveLocation)
        #expect(made.saved.location == draft.saveLocation)
        #expect(made.saved.project.deletingLastPathComponent().lastPathComponent == "Elsewhere")
        #expect(FileManager.default.fileExists(atPath: made.saved.model.path))
    }

    @Test("Use This Model saves the scan and its model as a new project", arguments: Reason.allCases)
    func useThisModel(_ reason: Reason) async throws {
        var record = Self.moved
        record.goal = .scan
        let (draft, flow) = try await opened(record)
        defer { draft.remove() }
        try apply(reason, to: draft)
        let scan = ScanModelSession(capture: flow.session, scan: ScanModelSession.sampleScan(), units: .objectCapture)
        await scan.settled()
        let window = try await TestWindow(ScanBuildView(session: scan, onUse: { _ in }, onClose: {}))
        defer { window.close() }
        let before = try draft.contents()
        #expect(await scan.use(to: draft.saveLocation) == nil)
        #expect(scan.problem?.offersNewProject == true)
        try await Snapshot.frames(20)
        #expect(window.alertButtons == ["Save as New Project", "Cancel"])
        #expect(try draft.contents() == before)

        scan.problem = nil
        let saved = try #require(await scan.useAsNewProject(to: draft.saveLocation))
        #expect(scan.problem == nil)
        #expect(saved.location == draft.saveLocation)
        #expect(saved.project.lastPathComponent == "A block")
        #expect(try files(in: saved.project).isSuperset(of: SavedDraftProject.files.map { "\(SavedDraftProject.folder)/\($0)" }
            + ["v1/A block.stl", "v1/A block.3mf", "v1/A block.recipe.json", "\(SavedDraftProject.folder)/capture.json", "forge.json"]))
        for (path, data) in before { #expect(try draft.contents()[path] == data, "\(path)") }
    }

    enum Page: CaseIterable { case typing, camera }

    @Test("The alert has Save as New Project beside Cancel, over the typing page and over the camera", arguments: Page.allCases)
    func alert(_ page: Page) async throws {
        let (draft, flow) = try await opened()
        defer { draft.remove() }
        try apply(.changedElsewhere, to: draft)
        let window = try await TestWindow(CreateHomeView(keptPlates: .preview(), flow: flow))
        defer { window.close() }
        if page == .camera {
            flow.openCamera(.part, zoomSource: nil)
            try await Snapshot.frames(60)
        }
        await flow.save(to: draft.saveLocation)
        try await Snapshot.frames(30)
        #expect(window.alertButtons == ["Save as New Project", "Cancel"])
    }

    @Test("Another failure's alert has only OK")
    func otherAlert() async throws {
        let flow = CreateFlow(session: CreateFlowTests.readyBlock())
        let window = try await TestWindow(CreateHomeView(keptPlates: .preview(), flow: flow))
        defer { window.close() }
        flow.session.photosBeingTaken = 1
        await flow.save(to: .onThisDevice(FileManager.default.temporaryDirectory))
        try await Snapshot.frames(30)
        #expect(window.alertButtons == ["OK"])
    }

    @Test("Library's dialog keeps its message only")
    func libraryDialog() async throws {
        let (draft, flow) = try await opened()
        let other = try SavedDraftProject()
        defer { draft.remove(); other.remove() }
        flow.session.description = "Mine"
        let session = flow.session, opener = LibraryDraftOpener()
        try apply(.changedElsewhere, to: draft)
        await opener.open(other.project, at: other.location, in: flow, router: AppRouter())
        await opener.saveFirst(to: draft.saveLocation, in: flow, router: AppRouter())
        #expect(opener.error == DraftProblem.message(for: ProjectWriter.WriteError.changedElsewhere))
        #expect(flow.problem == nil)
        #expect(flow.session === session)
        #expect(session.saved != nil)
    }

    @Test("Only a draft whose project changed or is gone is offered it")
    func otherProblems() {
        let others: [any Error] = [CocoaError(.fileWriteOutOfSpace), CocoaError(.fileWriteNoPermission), ProjectWriter.WriteError.noName,
                                   DraftProblem.Failure.photosArriving, DraftProblem.Failure.busy, SavedCapture.ReadError.noCapture]
        for error in others { #expect(!SaveProblem(error).offersNewProject, "\(error)") }
        #expect(SaveProblem(ProjectWriter.WriteError.changedElsewhere).offersNewProject)
        #expect(SaveProblem(ProjectWriter.WriteError.projectMissing).offersNewProject)
    }

    @Test("When the new project can't be saved either, the draft stays, and Save Draft makes one later")
    func newProjectFails() async throws {
        let (draft, flow) = try await opened()
        defer { draft.remove() }
        try apply(.projectMissing, to: draft)
        let session = flow.session
        await flow.save(to: draft.saveLocation)
        // A file where the folder for new projects should be.
        let blocked = draft.base.appendingPathComponent("a file")
        try Data().write(to: blocked)
        await flow.saveAsNewProject(to: .onThisDevice(blocked), openWorkspace: OpenWorkspaceAction { _ in })
        #expect(flow.problem != nil)
        #expect(flow.problem?.offersNewProject == false)
        #expect(flow.session === session)
        #expect(session.hasUnsavedChanges)
        flow.problem = nil
        await flow.save(to: draft.saveLocation)
        #expect(flow.problem == nil)
        #expect(FileManager.default.fileExists(atPath: draft.elsewhere.appendingPathComponent("A block/\(SavedDraftProject.folder)/capture.json").path))
    }

    @Test("Without AI on this device, the new project keeps the draft's AI level")
    func keepsAILevel() async throws {
        let draft = try SavedDraftProject(), flow = CreateFlow()
        defer { draft.remove() }
        flow.session.tier = .none
        await draft.open(in: flow)
        try apply(.projectMissing, to: draft)
        await flow.save(to: draft.saveLocation)
        await flow.saveAsNewProject(to: draft.saveLocation, openWorkspace: OpenWorkspaceAction { _ in })
        let file = draft.elsewhere.appendingPathComponent("A block/\(SavedDraftProject.folder)/capture.json")
        #expect(try JSONDecoder.forge.decode(CaptureRecord.self, from: Data(contentsOf: file)).aiAssistance == .help)
    }
}
