// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore
import Testing
@testable import Forge

@Suite("Continue on a project's page: who gets it, and what it asks first (forge-ios#473)", .serialized) @MainActor
struct LibraryDraftOpenerTests {
    /// Create with a draft that isn't saved.
    private func busyFlow() throws -> CreateFlow {
        let flow = CreateFlow()
        flow.session.description = "A spacer"
        try flow.session.addPhoto(Data("mine".utf8))
        return flow
    }

    @Test("A project with a capture and no model offers Continue, readable or not")
    func offered() throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        func offers(_ files: [ProjectFile] = []) -> Bool {
            let project = Project(url: draft.project, name: "First Name", files: files, isForgeProject: true)
            return LibraryDraftOpener.offersContinue(project, details: LibraryDetails.read(project))
        }
        #expect(offers())
        let gcode = ProjectFile(url: draft.project.appendingPathComponent("a.gcode"), kind: .gcode, folder: "", size: 1, modified: nil)
        #expect(offers([gcode]))
        let scan = ProjectFile(url: draft.capture.appendingPathComponent("model.usdz"), kind: .model, folder: SavedDraftProject.folder, size: 1, modified: nil)
        #expect(!offers([scan]))
        try draft.write("not json", to: "\(SavedDraftProject.folder)/capture.json")
        #expect(offers())
        try FileManager.default.removeItem(at: draft.project.appendingPathComponent("captures"))
        #expect(!offers())
    }

    @Test("With an unsaved draft in Create it asks, and replaces nothing until it's answered")
    func asks() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        let flow = try busyFlow(), router = AppRouter(), opener = LibraryDraftOpener()
        let session = flow.session
        await opener.open(draft.project, at: draft.location, in: flow, router: router)
        #expect(opener.asksAboutDraft)
        #expect(opener.error == nil)
        #expect(!opener.isOpening)
        #expect(flow.session === session)
        #expect(router.tab == .discover)
        #expect(FileManager.default.fileExists(atPath: session.photoURLs[0].path))
    }

    @Test("Save Draft keeps Create's draft as a project, then opens the other")
    func saveFirst() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        let flow = try busyFlow(), router = AppRouter(), opener = LibraryDraftOpener()
        await opener.open(draft.project, at: draft.location, in: flow, router: router)
        await opener.saveFirst(to: draft.saveLocation, in: flow, router: router)
        #expect(opener.error == nil)
        #expect(FileManager.default.fileExists(atPath: draft.elsewhere.appendingPathComponent("A spacer/forge.json").path))
        #expect(flow.session.description == "A block")
        #expect(flow.session.saved != nil)
        #expect(router.tab == .create)
        // Create's own alert says the next draft starts fresh, which it doesn't here.
        #expect(flow.savedProject == nil)
    }

    @Test("Discard Draft lets Create's draft go, then opens the other")
    func discardFirst() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        let flow = try busyFlow(), router = AppRouter(), opener = LibraryDraftOpener()
        let staging = flow.session.staging
        await opener.open(draft.project, at: draft.location, in: flow, router: router)
        opener.discardFirst(in: flow, router: router)
        #expect(flow.session.description == "A block")
        #expect(router.tab == .create)
        #expect(!FileManager.default.fileExists(atPath: staging.path))
        #expect(try FileManager.default.contentsOfDirectory(atPath: draft.elsewhere.path).isEmpty)
    }

    @Test("When Create's draft can't be saved it stays, and Library says why")
    func saveFirstFails() async throws {
        let draft = try SavedDraftProject(), other = try SavedDraftProject()
        defer { draft.remove(); other.remove() }
        let flow = CreateFlow(), router = AppRouter(), opener = LibraryDraftOpener()
        await other.open(in: flow)
        flow.session.description = "Mine"
        let session = flow.session
        try FileManager.default.removeItem(at: other.project)
        await opener.open(draft.project, at: draft.location, in: flow, router: router)
        #expect(opener.asksAboutDraft)
        await opener.saveFirst(to: draft.saveLocation, in: flow, router: router)
        #expect(opener.error == DraftProblem.message(for: ProjectWriter.WriteError.projectMissing))
        #expect(flow.session === session)
        #expect(session.description == "Mine")
        #expect(router.tab == .discover)
    }

    @Test("Photos still arriving are waited for, not left out of the save")
    func photosArriving() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        let flow = try busyFlow(), router = AppRouter(), opener = LibraryDraftOpener()
        let session = flow.session
        let (gate, open) = AsyncStream.makeStream(of: Void.self)
        let importing = Task { await session.importPhotos(count: 1) { _ in for await _ in gate {}; return nil } }
        while session.photosBeingAdded == 0 { await Task.yield() }
        await opener.open(draft.project, at: draft.location, in: flow, router: router)
        await opener.saveFirst(to: draft.saveLocation, in: flow, router: router)
        #expect(opener.error != nil)
        #expect(flow.session === session)
        #expect(try FileManager.default.contentsOfDirectory(atPath: draft.elsewhere.path).isEmpty)
        open.finish()
        _ = await importing.value
    }

    @Test("The draft already in Create is gone back to, with its changes")
    func sameDraft() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        let flow = CreateFlow(), router = AppRouter(), opener = LibraryDraftOpener()
        await draft.open(in: flow)
        flow.session.description = "Changed here"
        let session = flow.session
        flow.path = []
        await opener.open(draft.project, at: draft.location, in: flow, router: router)
        #expect(!opener.asksAboutDraft)
        #expect(flow.session === session)
        #expect(session.saved != nil)
        #expect(flow.path == [.typing])
        #expect(router.tab == .create)
    }

    @Test("A continued draft with nothing changed gives way without asking")
    func unchangedDraftGivesWay() async throws {
        let draft = try SavedDraftProject(), other = try SavedDraftProject()
        defer { draft.remove(); other.remove() }
        let flow = CreateFlow(), opener = LibraryDraftOpener()
        await other.open(in: flow)
        await opener.open(draft.project, at: draft.location, in: flow, router: AppRouter())
        #expect(!opener.asksAboutDraft)
        #expect(flow.session.saved?.project == draft.project)
    }

    @Test("A draft that can't be opened says why, each reason in its own words, and Create stays as it was")
    func saysWhy() async throws {
        let unreadable = try SavedDraftProject(), inCloud = try SavedDraftProject(), newer = try SavedDraftProject()
        var record = SavedDraftProject.record
        record.partShape = "gear"
        let laterShape = try SavedDraftProject(record), missing = try SavedDraftProject()
        let all = [unreadable, inCloud, newer, laterShape, missing]
        defer { all.forEach { $0.remove() } }
        try unreadable.write("not json", to: "\(SavedDraftProject.folder)/capture.json")
        try FileManager.default.moveItem(at: inCloud.capture.appendingPathComponent("photos/photo-002.jpg"),
                                         to: inCloud.capture.appendingPathComponent("photos/.photo-002.jpg.icloud"))
        try newer.write(#"{"format": 2}"#, to: "\(SavedDraftProject.folder)/capture.json")
        try FileManager.default.removeItem(at: missing.capture.appendingPathComponent("photos/photo-002.jpg"))
        let expected: [SavedCapture.ReadError] = [.unreadable, .inCloudOnly, .newerVersion, .newerVersion, .missingFile("photos/photo-002.jpg")]

        for (project, reason) in zip(all, expected) {
            let flow = CreateFlow(), router = AppRouter(), opener = LibraryDraftOpener()
            let session = flow.session
            await opener.open(project.project, at: project.location, in: flow, router: router)
            #expect(opener.error == DraftProblem.message(for: reason), "\(reason)")
            #expect(flow.session === session)
            #expect(router.tab == .discover)
        }
        #expect(Set(expected.map { DraftProblem.message(for: $0) }).count == 4)
    }

    @Test("Library's details follow a save into a project, which its files' dates don't show")
    func detailsFollowASave() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        let details = LibraryDetails()
        let project = Project(url: draft.project, name: "First Name", files: [], isForgeProject: true)
        await details.load([project]) { _ in draft.location }
        #expect(details.details[draft.project]?.captures.first?.description == "A block")
        let flow = CreateFlow()
        await draft.open(in: flow)
        flow.session.description = "A block for the shelf"
        await flow.save(to: draft.saveLocation)
        for _ in 0..<100 where details.details[draft.project]?.captures.first?.description != "A block for the shelf" {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(details.details[draft.project]?.captures.first?.description == "A block for the shelf")
    }
}
