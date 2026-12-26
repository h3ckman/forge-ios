// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import Testing
@testable import Forge

@Suite("Whose draft is open: Create's home and the typing page's subtitle (forge-ios#473)", .serialized, .timeLimit(.minutes(1))) @MainActor
struct CreateHomeStartsTests {
    /// The home's four ways to start.
    enum Start: CaseIterable {
        case measureAPart, scanAnObject, describeIt, makeAPart

        @MainActor func press(in flow: CreateFlow) {
            switch self {
            case .measureAPart: flow.startWithCamera(.part, zoomSource: CreateCameraRequest.partSource)
            case .scanAnObject: flow.startWithCamera(.scan, zoomSource: CreateCameraRequest.scanSource)
            case .describeIt: flow.startDescribing()
            case .makeAPart: flow.makeAPart()
            }
        }

        @MainActor func isShown(in flow: CreateFlow) -> Bool {
            switch self {
            case .measureAPart: flow.camera?.goal == .part && flow.session.goal == .part
            case .scanAnObject: flow.camera?.goal == .scan && flow.session.goal == .scan
            case .describeIt: flow.showsDescribeIt
            case .makeAPart: flow.path == [.typing]
            }
        }
    }

    @Test("A continued draft with nothing unsaved makes way for a new one, and stays in Library", arguments: Start.allCases)
    func makesWay(_ start: Start) async throws {
        let draft = try SavedDraftProject(), flow = CreateFlow()
        defer { draft.remove() }
        flow.session.tier = .none
        await draft.open(in: flow)
        flow.path = []
        let before = try draft.contents(), staging = flow.session.staging
        start.press(in: flow)
        #expect(start.isShown(in: flow))
        #expect(flow.session.saved == nil)
        #expect(flow.session.isEmpty)
        #expect(flow.session.tier == .none)
        #expect(!FileManager.default.fileExists(atPath: staging.path))
        #expect(try draft.contents() == before)
    }

    @Test("A continued draft with unsaved changes stays open", arguments: Start.allCases)
    func staysWithChanges(_ start: Start) async throws {
        let draft = try SavedDraftProject(), flow = CreateFlow()
        defer { draft.remove() }
        await draft.open(in: flow)
        flow.path = []
        flow.session.description = "Mine"
        let session = flow.session
        start.press(in: flow)
        #expect(start.isShown(in: flow))
        #expect(flow.session === session)
        #expect(session.description == "Mine")
    }

    @Test("A new draft stays open", arguments: Start.allCases)
    func newDraftStays(_ start: Start) {
        let flow = CreateFlow(session: CreateFlowTests.readyBlock()), session = flow.session
        start.press(in: flow)
        #expect(start.isShown(in: flow))
        #expect(flow.session === session)
    }

    @Test("The Action button's camera and the typing page's keep the open draft")
    func openCameraKeeps() async throws {
        let draft = try SavedDraftProject(), flow = CreateFlow()
        defer { draft.remove() }
        await draft.open(in: flow)
        let session = flow.session
        flow.openCamera(.part, zoomSource: nil)
        #expect(flow.session === session)
        #expect(flow.camera != nil)
    }

    /// Its files are being copied.
    @Test("A draft being saved doesn't make way")
    func staysWhileSaving() async throws {
        let draft = try SavedDraftProject(), flow = CreateFlow()
        defer { draft.remove() }
        await draft.open(in: flow)
        let session = flow.session
        let held = await HeldProject(draft.project)
        let saving = Task { await flow.save(to: draft.saveLocation) }
        while !flow.isBusy { await Task.yield() }
        flow.makeAPart()
        #expect(flow.session === session)
        held.release()
        await saving.value
        #expect(flow.problem == nil)
    }

    @Test("The typing page of a continued draft says From Library under its title, and a new draft's says nothing")
    func subtitle() async throws {
        let draft = try SavedDraftProject(), flow = CreateFlow()
        defer { draft.remove() }
        flow.path = [.typing]
        let window = try await TestWindow(CreateHomeView(keptPlates: .preview(), flow: flow))
        defer { window.close() }
        #expect((window.subtitle ?? "").isEmpty)
        await draft.open(in: flow)
        try #require(flow.session.saved != nil)
        try await Snapshot.frames(10)
        #expect(window.subtitle == "From Library")
    }
}
