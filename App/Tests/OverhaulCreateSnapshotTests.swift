// SPDX-License-Identifier: AGPL-3.0-only
import GCodeKit
import PrinterKit
import ProjectFormat
import ProjectStore
import class SlicerKit.SlicingSession
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// The rebuilt Create, camera, scan and plate, one picture per core view for the overhaul's
/// Phase 2 review (`docs/ui/screens.md`, C1, C2 and C3; forge#212): Create's home with Continue
/// (and at accessibility text), Describe It, the typing page (also with a draft from
/// Library, and the alert that offers Save as New Project), the camera cover with no camera
/// and its panel, the scan's review and Build Model, the plate with its inspector (iPad), the
/// plate's Preview, its hand-off and the G-code viewer; the Generators shelf with Sampo3D's generators, and a
/// generator's editor. The sample data is the previews'; the plate's canvas
/// and the camera draw placeholders (RealityKit and the camera don't draw offscreen), while the
/// G-code draws with Metal. References are
/// `Snapshots/overhaul-create-*.png`.
@Suite("Overhaul Create snapshots", .serialized) @MainActor
struct OverhaulCreateSnapshotTests {
    private func snapshot(_ view: some View, _ layout: Snapshot.Layout, _ name: String, frames: Int = 0,
                          scrolledToEnd: Bool = false,
                          until ready: @escaping @MainActor () -> Bool = { true }) async throws {
        var drawn = 0
        let view = view
            .environment(\.locale, Locale(identifier: "en_US"))
            .environment(\.timeZone, TimeZone(identifier: "UTC")!)
            .appStores()
        let image = try await AppSnapshot.render(view, in: layout, scrolledToEnd: scrolledToEnd) {
            drawn += 1
            return drawn > frames && ready()
        }
        try AppSnapshot.assert(image, named: "overhaul-create-\(name)-\(layout.name)")
    }

    // MARK: C1: Create

    @Test("Create's home with Continue", arguments: [Snapshot.Layout.compact, .compactAX])
    func home(_ layout: Snapshot.Layout) async throws {
        let view = CreateHomeView(keptPlates: KeptPlates.preview(), showingSettings: .constant(false),
                                  flow: CreateFlow(session: .sample()))
            .environment(\.generatorShelf, BuiltGenerators.sampleData)
            .environment(\.openGenerator, OpenGeneratorAction { _, _ in })
            .environment(\.aiServices, AIServices())
        try await snapshot(view, layout, "home", frames: 10)
    }

    /// The shelf with the generators Sampo3D ships: Name Keychain and Name Plate follow Describe
    /// It and Make a Part (the iPad's three columns show them; a phone peeks at the next).
    @Test("Create's home with the generators Sampo3D ships", arguments: [Snapshot.Layout.compact, .compactAX, .compactDark, .expanded])
    func homeGenerators(_ layout: Snapshot.Layout) async throws {
        let view = CreateHomeView(keptPlates: KeptPlates.preview(), showingSettings: .constant(false), flow: CreateFlow())
            .environment(\.generatorShelf, BuiltGenerators.core)
            .environment(\.aiServices, AIServices())
        try await snapshot(view, layout, "home-generators", frames: 10)
    }

    /// A generator's editor, built from its manifest, once its values are checked and built.
    @Test("Name Keychain's editor", arguments: [Snapshot.Layout.compact, .compactAX, .compactDark])
    func generatorEditor(_ layout: Snapshot.Layout) async throws {
        let model = GeneratorEditorModel.sample("text-keychain")
        await model.settled()
        let view = GeneratorEditorView(model: model) { _ in }
            .environment(\.displayUnits, DisplayUnits(length: .millimeters))
        try await snapshot(view, layout, "generator-keychain", frames: 5) { !model.isChecking }
    }

    /// The same editor at accessibility text, scrolled to its end: its number rows put the title,
    /// the field and the stepper one under another, each within the width.
    @Test("Name Keychain's editor at accessibility text, at its end")
    func generatorEditorEnd() async throws {
        let model = GeneratorEditorModel.sample("text-keychain")
        await model.settled()
        let view = GeneratorEditorView(model: model) { _ in }
            .environment(\.displayUnits, DisplayUnits(length: .millimeters))
        try await snapshot(view, .compactAX, "generator-keychain-end", frames: 5, scrolledToEnd: true) { !model.isChecking }
    }

    @Test("Name Plate's editor, with values Make waits on")
    func generatorEditorInvalid() async throws {
        let model = GeneratorEditorModel.sampleInvalid
        await model.settled()
        let view = GeneratorEditorView(model: model) { _ in }
            .environment(\.displayUnits, DisplayUnits(length: .millimeters))
        try await snapshot(view, .compact, "generator-plate-invalid", frames: 5) { !model.isChecking }
    }

    @Test("Describe It")
    func describeIt() async throws {
        let view = Color.clear.sheet(isPresented: .constant(true)) {
            DescribeItSheetView(session: CaptureSession(), providerName: "Apple Intelligence") { _ in }
        }
        try await snapshot(view, .compact, "describe-it")
    }

    @Test("The typing page, with a shape and sizes")
    func typing() async throws {
        let session = CaptureSession.sample()
        session.shapeChoice = .holder
        let view = NavigationStack { TypingFormView() }
            .environment(CreateFlow(session: session))
            .environment(\.aiServices, AIServices())
        try await snapshot(view, .compact, "typing")
    }

    /// Create on the typing page, with a draft continued from Library.
    private func continued(_ draft: SavedDraftProject) async -> (some View, CreateFlow) {
        let flow = CreateFlow()
        await draft.open(in: flow)
        let view = CreateHomeView(keptPlates: KeptPlates.preview(), flow: flow)
            .environment(\.aiServices, AIServices())
            .environment(\.displayUnits, DisplayUnits(length: .millimeters))
        return (view, flow)
    }

    private static let block: CaptureRecord = {
        var record = SavedDraftProject.record
        record.photos = []
        return record
    }()

    @Test("The typing page of a draft continued from Library", arguments: [Snapshot.Layout.compact, .compactAX, .expanded])
    func typingContinued(_ layout: Snapshot.Layout) async throws {
        let draft = try SavedDraftProject(Self.block)
        defer { draft.remove() }
        try await snapshot(continued(draft).0, layout, "typing-continued", frames: 10)
    }

    @Test("Save as New Project, when the draft in Library changed", arguments: [Snapshot.Layout.compact, .compactDark, .expanded])
    func saveAsNewProject(_ layout: Snapshot.Layout) async throws {
        let draft = try SavedDraftProject(Self.block)
        defer { draft.remove() }
        let (view, flow) = await continued(draft)
        flow.problem = SaveProblem(ProjectWriter.WriteError.changedElsewhere)
        try await snapshot(view, layout, "save-as-new-project", frames: 10)
    }

    // MARK: C2: the camera and scan

    @Test("The camera cover with no camera, and its panel")
    func cameraPanel() async throws {
        let flow = CreateFlow(session: .sample())
        let view = CameraScreenView(session: flow.session, camera: nil, drawsCamera: false, showsPanel: true)
            .environment(flow)
        try await snapshot(view, .compact, "camera-panel", frames: 10)
    }

    @Test("The scan's review, with sample photos")
    func scanReview() async throws {
        let view = ScanBuildView(session: .sampleStart(size: true), onUse: { _ in }, onClose: {}, onWalkAround: {},
                                 onAddPhotos: { _ in })
        try await snapshot(view, .compact, "scan-review", frames: 10)
    }

    @Test("Build Model, ready")
    func buildModel() async throws {
        let session = ScanModelSession.sample()
        await session.settled()
        let view = ScanBuildView(session: session, onUse: { _ in }, onClose: {}, onWalkAround: {}, onAddPhotos: { _ in })
        try await snapshot(view, .compact, "build-model", frames: 10)
    }

    // MARK: C3: the plate and G-code

    private func plate(sliced: Bool = false, slicer: (any PlateSlicing)? = nil, printer: PrinterRecord? = nil) async -> WorkspaceModel {
        let slicer = slicer ?? (sliced ? TowerSlicer() : StandInSlicer(stageDelay: .zero))
        let model = WorkspaceModel(title: "Brackets", slicers: [slicer], printer: printer, checker: nil,
                                   activity: SliceActivity(isEnabled: false))
        await model.loadProfiles()
        model.addTestCube()
        model.addTestCube()
        if sliced {
            model.startSlice()
            await model.waitForSlice()
        }
        return model
    }

    /// In the iPad's window, where the inspector is a column: the phone's inspector sheet doesn't
    /// come up in a snapshot's window (the live shots show the phone's plate).
    @Test("The plate with the inspector")
    func plateInspector() async throws {
        let model = await plate()
        let view = PlateEditorView(session: WorkspaceSession(model: model), keptPlates: KeptPlates.preview(), libraryFolder: nil,
                                   drawsCanvas: false, inspectorShown: true)
        try await snapshot(view, .expanded, "plate-inspector", frames: 30)
    }

    /// A saved printer the slicer doesn't know: the bar's button asks for it in Slice's place, and
    /// on the iPad the inspector marks the row that needs an answer.
    @Test("The plate asks which printer", arguments: [Snapshot.Layout.compact, .compactAX, .expanded])
    func whichPrinter(_ layout: Snapshot.Layout) async throws {
        let model = await plate(printer: .previewUnknown)
        try #require(model.question != nil)
        let view = PlateEditorView(session: WorkspaceSession(model: model), keptPlates: KeptPlates.preview(), libraryFolder: nil,
                                   drawsCanvas: false, inspectorShown: layout.name == Snapshot.Layout.expanded.name)
        try await snapshot(view, layout, "plate-which-printer", frames: 30)
    }

    /// The inspector's settings page, which the phone shows in a sheet that doesn't come up here.
    @Test("The plate after a slice stopped for memory", arguments: [Snapshot.Layout.compact, .compactDark])
    func sliceStoppedForMemory(_ layout: Snapshot.Layout) async throws {
        let failure = SlicingSession.Error.insufficientMemory(estimated: 400_000_000, available: 900_000_000)
        let model = await plate(slicer: FakeSlicer(profiles: StandInSlicer.catalog, failure: (objectCount: 2, error: failure)))
        model.startSlice()
        await model.waitForSlice()
        guard case .failed = model.slice else {
            Issue.record("not stopped: \(model.slice)")
            return
        }
        let view = NavigationStack { PlateSettingsFormView(model: model, showsObjects: true, importModel: {}) }
        try await snapshot(view, layout, "plate-low-memory", frames: 30)
    }

    /// A plate whose printer both slicers know.
    private func plateWithTwoSlicers() async -> WorkspaceModel {
        let slicers = [StandInSlicer(id: "orcaslicer", name: "OrcaSlicer", stageDelay: .zero),
                       StandInSlicer(id: "prusaslicer", name: "PrusaSlicer", isPrerelease: true, stageDelay: .zero)]
        let model = WorkspaceModel(title: "Brackets", slicers: slicers, checker: nil, activity: SliceActivity(isEnabled: false))
        await model.loadProfiles()
        model.addTestCube()
        model.addTestCube()
        return model
    }

    /// After a switch to PrusaSlicer, with what it changed. On the iPad in the plate's own window.
    @Test("The plate's slicer choice", arguments: [Snapshot.Layout.compact, .compactDark, .compactAX, .expanded, .expandedDark])
    func slicerChoice(_ layout: Snapshot.Layout) async throws {
        let model = await plateWithTwoSlicers()
        model.chooseSlicer("prusaslicer")
        model.slicerChange = SlicerChange(slicer: "PrusaSlicer", replacements: [
            .init(kind: .process, from: "0.20 mm Normal", to: "0.20 mm Standard"),
            .init(kind: .filament, from: "Silk PLA", to: "Generic PLA"),
        ])
        if layout.regular {
            let view = PlateEditorView(session: WorkspaceSession(model: model), keptPlates: KeptPlates.preview(), libraryFolder: nil,
                                       drawsCanvas: false, inspectorShown: true)
            try await snapshot(view, layout, "plate-slicer-choice", frames: 30)
        } else {
            let view = NavigationStack { PlateSettingsFormView(model: model, showsObjects: true, importModel: {}) }
            try await snapshot(view, layout, "plate-slicer-choice", frames: 30)
        }
    }

    @Test("The plate when a slicer's settings can't be read", arguments: [Snapshot.Layout.compact, .compactDark])
    func slicerUnreadable(_ layout: Snapshot.Layout) async throws {
        let model = await SlicerChoiceTests.plate(slicers: SlicerChoiceTests.slicers(unreadable: "prusaslicer"))
        let view = NavigationStack { PlateSettingsFormView(model: model, showsObjects: true, importModel: {}) }
        try await snapshot(view, layout, "plate-slicer-unreadable", frames: 30)
    }

    @Test("The plate's memory warning", arguments: [Snapshot.Layout.compact, .compactDark, .expanded, .expandedDark])
    func memoryWarning(_ layout: Snapshot.Layout) async throws {
        let model = await plateWithTwoSlicers()
        model.memoryWarning = MemoryWarning(needed: 2_900_000_000, available: 1_800_000_000)
        let view = PlateEditorView(session: WorkspaceSession(model: model), keptPlates: KeptPlates.preview(), libraryFolder: nil,
                                   drawsCanvas: false, inspectorShown: layout.regular)
        try await snapshot(view, layout, "plate-memory-warning", frames: 60)
    }

    /// With SlicerKit's preview drawing, which Metal does in a snapshot's window.
    @Test("The plate's Preview with the layer scrubber")
    func platePreview() async throws {
        let model = await plate(sliced: true)
        #expect(model.hasGCode)
        let view = PlatePreviewView(model: model)
        try await snapshot(view, .compact, "plate-preview", frames: 10) {
            if case .loaded = model.preview { true } else { false }
        }
    }

    /// The hand-off for a sliced plate: Print alone under the printer, Upload Only below it, then
    /// Export G-code (at accessibility text, scrolled to the end, where they are). The Ender's name
    /// and look on demo mode's simulated printer, connected before the page draws, so the picture
    /// never depends on a printer on the network.
    @Test("The plate's hand-off, with Print and Upload Only", arguments: [Snapshot.Layout.compact, .compactAX])
    func plateHandOff(_ layout: Snapshot.Layout) async throws {
        var ender = PrinterRecord.previewEnder
        ender.connection = .init(connector: .demo, address: "")
        let model = await plate(sliced: true, printer: ender)
        try #require(model.printBlocker == nil)
        let store = PrinterStore()
        store.connect(to: ender)
        for _ in 0..<100 where store.link != .connected {
            try await Task.sleep(for: .milliseconds(20))
        }
        try #require(store.link == .connected)
        let handOff = PlateHandOff(model: model, store: store)
        model.show(.handOff)
        await handOff.follow(handOff.need(inspectorIsShown: true))
        try #require(handOff.data != nil)
        let view = NavigationStack { PlateHandOffView(handOff: handOff) }
        try await snapshot(view, layout, "plate-hand-off", frames: 30, scrolledToEnd: layout.accessibilityText)
    }

    @Test("The G-code viewer")
    func gcodeViewer() async throws {
        let view = GCodeViewerView(file: OpenedGCode(url: URL(filePath: "/tmp/Brackets_0.20mm_PLA.gcode")),
                                   printers: PrinterLibrary(records: []), initialState: .loaded(GCodeDocument(string: TowerSlicer.gcode)))
        try await snapshot(view, .compact, "gcode-viewer", frames: 10)
    }
}

/// The stand-in slicer's profiles and numbers, with a G-code file of forty layers of a 20 mm
/// square and a tool change halfway, so Preview has layers to scrub.
private struct TowerSlicer: PlateSlicing {
    private let standIn = StandInSlicer(stageDelay: .zero)
    var id: String { standIn.id }
    var name: String { standIn.name }
    var isPrerelease: Bool { false }
    var version: String { standIn.version }
    var isStandIn: Bool { false }
    var unavailableReason: String? { nil }

    static let gcode: String = {
        var lines = ["G28", "G90", "M83"]
        for layer in 1...40 {
            lines.append(";LAYER_CHANGE")
            lines.append("G1 Z\(Double(layer) * 0.2) F600")
            if layer == 21 { lines.append("T1") }
            lines += ["G1 X10 Y10 F3000", "G1 X30 Y10 E1 F1200", "G1 X30 Y30 E1", "G1 X10 Y30 E1", "G1 X10 Y10 E1"]
        }
        return lines.joined(separator: "\n")
    }()

    func profiles() async throws -> SlicerProfiles { try await standIn.profiles() }

    func processValues(for selection: ProfileSelection) async throws -> CommonSettings {
        try await standIn.processValues(for: selection)
    }

    func slice(_ request: SliceRequest) -> AsyncThrowingStream<SliceEvent, Error> {
        AsyncThrowingStream { continuation in
            do {
                try FileManager.default.createDirectory(at: request.outputFolder, withIntermediateDirectories: true)
                let url = request.outputFolder.appendingPathComponent("Brackets_0.20mm_PLA.gcode")
                try Data(Self.gcode.utf8).write(to: url)
                let estimate = StandInSlicer.estimate(request, slicer: name, version: version)
                continuation.yield(.finished(SliceResult(
                    duration: estimate.duration, filamentGrams: estimate.filamentGrams, layers: 40, slicer: name,
                    slicerVersion: version, warnings: [], gcode: url,
                    provenance: SliceProvenance(
                        engineID: "stand-in", engineName: name, engineVersion: version, engineRevision: 0, engineLicense: "none",
                        kitVersion: "none",
                        profiles: [
                            .init(kind: "printer", id: request.profiles.printer, name: "Creality Ender-3 Pro 0.4 nozzle"),
                            .init(kind: "process", id: request.profiles.process, name: "0.20mm Standard"),
                            .init(kind: "filament", id: request.profiles.filament, name: "Generic PLA"),
                        ]),
                    material: "PLA")))
                continuation.finish()
            } catch {
                continuation.finish(throwing: error)
            }
        }
    }
}
