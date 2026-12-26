// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// The typing page and Build Model in a window, with a draft continued from Library.
@Suite("Create's pages while a continued draft is typed in and saved (forge-ios#473)", .serialized, .timeLimit(.minutes(1))) @MainActor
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

    // MARK: Back, and what the page shows afterwards

    /// Back, and the draft opened again from Create's Continue.
    private func leaveAndReturn(_ flow: CreateFlow) async throws {
        flow.path = []
        try await Snapshot.frames(60)
        flow.showTyping()
        try await Snapshot.frames(60)
    }

    @Test("After Back without Done, a continued draft's field shows the size that's made and saved")
    func backInAContinuedDraft() async throws {
        let draft = try SavedDraftProject(), flow = CreateFlow()
        defer { draft.remove() }
        await draft.open(in: flow)
        let window = try await home(flow)
        defer { window.close() }
        try await window.type("42", in: try #require(window.sizeFields.first { $0.text == "20" }))
        try await leaveAndReturn(flow)
        #expect(window.sizeFields.map(\.text) == ["42", "30", "10"])
        await flow.makeIt(to: draft.saveLocation, openWorkspace: OpenWorkspaceAction { _ in })
        #expect(flow.problem == nil)
        let run = try JSONDecoder.forge.decode(GeneratorMaker.Run.self, from: Data(contentsOf: draft.project.appendingPathComponent("v1/generator.json")))
        let box = try #require(run.outputs.first).bounds
        #expect(abs(box.max[0] - box.min[0] - 42) < 0.01)
        let width = try #require(try draft.savedRecord().dimensions.first { $0.label == "Width" })
        #expect(width.readings.map(\.valueMM) == [21, 20, 42])
    }

    @Test("After Back without Done, a new draft's field shows the size, and typing another keeps it")
    func backInANewDraft() async throws {
        let flow = CreateFlow()
        flow.session.description = "A block"
        flow.showTyping()
        let window = try await home(flow)
        defer { window.close() }
        try await window.type("42", in: try #require(window.sizeFields.first))
        try await leaveAndReturn(flow)
        #expect(window.sizeFields.map(\.text) == ["42", "", ""])
        try await window.type("12", in: try #require(window.sizeFields.last))
        window.endEditing()
        try await Snapshot.frames(10)
        let sizes = flow.session.record.dimensions.compactMap { $0.best?.valueMM }
        #expect(sizes.sorted() == [12, 42])
    }

    /// A draft with so many sizes that the first and last are never on screen together.
    private static let manySizes: CaptureRecord = {
        var record = SavedDraftProject.record
        record.dimensions += (1...24).map { index in
            PartDimension(label: "Slot \(index)", readings: [DimensionReading(valueMM: Double(100 + index), source: .typed, taken: SavedDraftProject.created)])
        }
        return record
    }()

    @Test("Other sizes scrolling out of view add nothing while one is typed")
    func otherRowsScrollAway() async throws {
        let draft = try SavedDraftProject(Self.manySizes), flow = CreateFlow()
        defer { draft.remove() }
        await draft.open(in: flow)
        let window = try await home(flow)
        defer { window.close() }
        try await window.scroll(to: 500)
        let shown = window.sizeFields, before = shown.compactMap(\.text)
        let typedIn = try #require(shown.dropFirst(shown.count / 2).first)
        let value = try #require(Double(typedIn.text ?? ""))
        let label = try #require(flow.session.record.dimensions.first { $0.best?.valueMM == value }).label
        try await window.type("4", in: typedIn)
        for offset in [250, 750] as [CGFloat] { try await window.scroll(to: offset) }
        let gone = Set(before).subtracting(window.sizeFields.compactMap(\.text))
        #expect(gone.count > 1, "Other rows have to go for this to test anything")
        #expect(flow.session.record.dimensions == Self.manySizes.dimensions)
        try await window.type("42", in: typedIn)
        await flow.save(to: draft.saveLocation)
        #expect(flow.problem == nil)
        let saved = try draft.savedRecord().dimensions
        let typed = try #require(saved.first { $0.label == label })
        #expect(typed.readings.map(\.valueMM) == [value, 42])
        #expect(saved.filter { $0.label != label } == Self.manySizes.dimensions.filter { $0.label != label })
    }

    @Test("Clear on an AI size that's been typed over leaves the typed one, on the page and saved", arguments: ["Depth", "Wall"])
    func clearATypedOverSize(_ label: String) async throws {
        var record = SavedDraftProject.record
        record.dimensions.append(PartDimension(label: "Wall", readings: [
            DimensionReading(valueMM: 3, source: .aiInferred, taken: SavedDraftProject.created, aiProvider: "Apple on device")]))
        let draft = try SavedDraftProject(record), flow = CreateFlow()
        defer { draft.remove() }
        await draft.open(in: flow)
        let session = flow.session
        let window = try await home(flow)
        defer { window.close() }
        let dimension = try #require(session.record.dimensions.first { $0.label == label }), reading = try #require(dimension.best)
        session.markForReview([reading.id])
        let (its, other) = label == "Depth" ? ("30", "3") : ("3", "30")
        let field = try #require(window.sizeFields.first { $0.text == its })
        try await window.type("42", in: field)
        session.clearAIValue(reading.id, from: dimension.id)
        try await Snapshot.frames(20)
        #expect(session.record.dimensions.first { $0.label == label }?.readings.map(\.valueMM) == [42])
        window.endEditing()
        try await Snapshot.frames(10)
        let shown = window.sizeFields.compactMap(\.text).sorted()
        #expect(shown == ["10", "20", other, "42"])
        await flow.save(to: draft.saveLocation)
        #expect(flow.problem == nil)
        let saved = try #require(try draft.savedRecord().dimensions.first { $0.label == label })
        #expect(saved.readings.map(\.valueMM) == [42])
    }

    /// On iPad the panel stays beside the camera, with its field still in use, as Build Model opens.
    @Test("The camera's Build Model matches the scan to a size still in its field")
    func sizeInBuildModel() async throws {
        var record = SavedDraftProject.record
        record.goal = .scan
        let draft = try SavedDraftProject(record), flow = CreateFlow()
        defer { draft.remove() }
        await draft.open(in: flow)
        let session = flow.session, width = try #require(session.record.dimensions.first)
        session.sizeBeingTyped = .init(label: width.label, prompt: width.prompt.flatMap(DimensionPrompt.with(id:)), valueMM: 42)
        let scan = try #require(ScanFlowState().model(for: session))
        #expect(scan.dimensions.first?.best?.valueMM == 42)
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
