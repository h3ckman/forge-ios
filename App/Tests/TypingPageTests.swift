// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// The typing page and Build Model in a window, with a draft continued from Library.
@Suite("Create's pages while a continued draft is typed in and saved (forge-ios#473)", .serialized) @MainActor
struct TypingPageTests {
    private func home(_ flow: CreateFlow) async throws -> TestWindow {
        try await TestWindow(CreateHomeView(keptPlates: .preview(), flow: flow))
    }

    // MARK: A size still in its field

    enum Way: CaseIterable { case saveDraft, makeIt, libraryDialog }

    @Test("A size still in its field, with no Done, is what's saved and made", arguments: Way.allCases)
    func sizeInItsField(_ way: Way) async throws {
        let draft = try SavedDraftProject(), other = try SavedDraftProject()
        defer { draft.remove(); other.remove() }
        let flow = CreateFlow()
        await draft.open(in: flow)
        let window = try await home(flow)
        defer { window.close() }
        try await window.type("42", in: try #require(window.sizeFields.first { $0.text == "20" }))
        switch way {
        case .saveDraft:
            await flow.save(to: draft.saveLocation)
        case .makeIt:
            await flow.makeIt(to: draft.saveLocation, openWorkspace: OpenWorkspaceAction { _ in })
            let run = try JSONDecoder.forge.decode(GeneratorMaker.Run.self, from: Data(contentsOf: draft.project.appendingPathComponent("v1/generator.json")))
            let box = try #require(run.outputs.first).bounds
            #expect(abs(box.max[0] - box.min[0] - 42) < 0.01)
        case .libraryDialog:
            let opener = LibraryDraftOpener(), router = AppRouter()
            await opener.open(other.project, at: other.location, in: flow, router: router)
            #expect(opener.asksAboutDraft)
            await opener.saveFirst(to: draft.saveLocation, in: flow, router: router)
            #expect(opener.error == nil)
            #expect(flow.session.saved?.project == other.project)
        }
        #expect(flow.problem == nil)
        let width = try #require(try draft.savedRecord().dimensions.first { $0.label == "Width" })
        #expect(width.best?.valueMM == 42)
        #expect(width.best?.source == .typed)
        #expect(width.readings.count == 3)
        // Nothing typed there reaches the next draft, once the field lets go of it.
        window.endEditing()
        try await Snapshot.frames(10)
        #expect(flow.session.record.dimensions == (way == .libraryDialog ? SavedDraftProject.record.dimensions : []))
    }

    /// Its row was one still wanted, and stays the same row, with the keyboard, once it has a size.
    @Test("A size typed for the first time counts too")
    func firstSizeInItsField() async throws {
        var record = SavedDraftProject.record
        record.dimensions.removeLast()
        let draft = try SavedDraftProject(record)
        defer { draft.remove() }
        let flow = CreateFlow()
        await draft.open(in: flow)
        let session = flow.session
        let window = try await home(flow)
        defer { window.close() }
        #expect(!session.hasUnsavedChanges)
        try await window.type("12", in: try #require(window.sizeFields.last))
        #expect(session.hasUnsavedChanges)
        await flow.save(to: draft.saveLocation)
        #expect(flow.problem == nil)
        #expect(try draft.savedRecord().dimensions.first { $0.prompt == DimensionPrompt.height.id }?.best?.valueMM == 12)
        try await Snapshot.frames(10)
        #expect(flow.session.isEmpty)
    }

    @Test("A number that's no new size changes nothing, and the field shows what was there", arguments: ["", "0", "20"])
    func nothingNew(_ text: String) async throws {
        let draft = try SavedDraftProject(), flow = CreateFlow()
        defer { draft.remove() }
        await draft.open(in: flow)
        let window = try await home(flow)
        defer { window.close() }
        let field = try #require(window.sizeFields.first)
        try await window.type(text, in: field)
        #expect(!flow.session.hasUnsavedChanges)
        window.endEditing()
        try await Snapshot.frames(10)
        #expect(field.text == "20")
        #expect(!flow.session.hasUnsavedChanges)
    }

    @Test("The camera's panel counts a size in its field too, and keeps its row")
    func sizeInThePanel() async throws {
        var record = SavedDraftProject.record
        record.dimensions.removeLast()
        let draft = try SavedDraftProject(record), flow = CreateFlow()
        defer { draft.remove() }
        await draft.open(in: flow)
        let session = flow.session
        let window = try await TestWindow(CapturePanelView(controller: CameraController(session: session), session: session, onBuildModel: nil))
        defer { window.close() }
        try await window.type("12", in: try #require(window.sizeFields.last))
        await flow.save(to: draft.saveLocation)
        try await Snapshot.frames(10)
        #expect(flow.problem == nil)
        #expect(try draft.savedRecord().dimensions.first { $0.prompt == DimensionPrompt.height.id }?.best?.valueMM == 12)
    }

    @Test("A size removed while its number is still in the field stays removed")
    func removedSizeStaysRemoved() async throws {
        let draft = try SavedDraftProject(), flow = CreateFlow()
        defer { draft.remove() }
        await draft.open(in: flow)
        let session = flow.session
        let width = try #require(session.record.dimensions.first)
        session.sizeBeingTyped = .init(label: width.label, prompt: width.prompt.flatMap(DimensionPrompt.with(id:)), valueMM: 42)
        session.removeDimensions(at: [0])
        #expect(session.sizeBeingTyped == nil)
        await flow.save(to: draft.saveLocation)
        #expect(flow.problem == nil)
        #expect(try !draft.savedRecord().dimensions.contains { $0.label == width.label })
    }

    @Test("Use This Model counts a size still in its field")
    func sizeInUseThisModel() async throws {
        var record = SavedDraftProject.record
        record.goal = .scan
        let draft = try SavedDraftProject(record), flow = CreateFlow()
        defer { draft.remove() }
        await draft.open(in: flow)
        let width = try #require(flow.session.record.dimensions.first)
        let scan = ScanModelSession(capture: flow.session, scan: ScanModelSession.sampleScan(), units: .objectCapture)
        await scan.settled()
        flow.session.sizeBeingTyped = .init(label: width.label, prompt: width.prompt.flatMap(DimensionPrompt.with(id:)), valueMM: 42)
        _ = try await scan.save(to: draft.saveLocation, application: "Forge test")
        #expect(try draft.savedRecord().dimensions.first { $0.label == width.label }?.best?.valueMM == 42)
    }

    @Test("A size's number joins the draft when its field goes off screen")
    func sizeInAFieldThatGoes() async throws {
        let draft = try SavedDraftProject(), flow = CreateFlow()
        defer { draft.remove() }
        await draft.open(in: flow)
        let session = flow.session
        let window = try await TestWindow(CapturePanelView(controller: CameraController(session: session), session: session, onBuildModel: nil))
        try await window.type("42", in: try #require(window.sizeFields.first))
        #expect(session.sizeBeingTyped?.valueMM == 42)
        window.close()
        try await Snapshot.frames(10)
        #expect(session.sizeBeingTyped == nil)
        #expect(session.record.dimensions.first?.best?.valueMM == 42)
    }

    // MARK: While a save runs

    @Test("While a save runs, nothing on the typing page can be changed")
    func typingPageHolds() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        let flow = CreateFlow()
        await draft.open(in: flow)
        flow.session.description = "A block for the shelf"
        let window = try await home(flow)
        defer { window.close() }
        #expect(window.sizeFields.map(\.isEnabled) == [true, true, true])
        for title in ["Camera", "Add"] { #expect(try window.barButton(title).isEnabled) }

        let held = await HeldProject(draft.project)
        let saving = Task { await flow.save(to: draft.saveLocation) }
        while !flow.isBusy { await Task.yield() }
        try await Snapshot.frames(5)
        #expect(flow.isBusy)
        #expect(window.sizeFields.map(\.isEnabled) == [false, false, false])
        for title in ["Camera", "Add"] { #expect(try !window.barButton(title).isEnabled) }
        held.release()
        await saving.value
        #expect(flow.problem == nil)
    }

    @Test("While Use This Model saves, Build Model's X is off")
    func buildModelHolds() async throws {
        var record = SavedDraftProject.record
        record.goal = .scan
        let draft = try SavedDraftProject(record)
        defer { draft.remove() }
        let flow = CreateFlow()
        await draft.open(in: flow)
        let scan = ScanModelSession(capture: flow.session, scan: ScanModelSession.sampleScan(), units: .objectCapture)
        await scan.settled()
        let window = try await TestWindow(ScanBuildView(session: scan, onUse: { _ in }, onClose: {}))
        defer { window.close() }
        #expect(try window.barButton(nil).isEnabled)
        let held = await HeldProject(draft.project)
        let saving = Task { try await scan.save(to: draft.saveLocation, application: "Forge test") }
        try await Snapshot.frames(10)
        #expect(try !window.barButton(nil).isEnabled)
        held.release()
        #expect(try await saving.value.project == draft.project)
    }
}
