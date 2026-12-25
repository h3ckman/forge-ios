// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import ModelViewer
import PrinterKit
import ProjectStore
import SlicerKit
@testable import Forge

/// The slicing seam, profile matching, and what a slice writes (forge D-12, D-42).
@Suite("Slicing") @MainActor struct SlicingTests {
    // MARK: Profiles

    static let orcaLike: SlicerProfiles = {
        let printers = [
            ProfileChoice(id: "Creality Ender-3 Pro 0.4 nozzle", name: "Creality Ender-3 Pro 0.4 nozzle", vendor: "Creality",
                          model: "Creality Ender-3 Pro", nozzleDiameter: 0.4),
            ProfileChoice(id: "Creality Ender-3 Pro 0.6 nozzle", name: "Creality Ender-3 Pro 0.6 nozzle", vendor: "Creality",
                          model: "Creality Ender-3 Pro", nozzleDiameter: 0.6),
            ProfileChoice(id: "Creality Ender-3 S1 Pro 0.4 nozzle", name: "Creality Ender-3 S1 Pro 0.4 nozzle", vendor: "Creality",
                          model: "Creality Ender-3 S1 Pro", nozzleDiameter: 0.4),
            ProfileChoice(id: "Creality K1 (0.4 nozzle)", name: "Creality K1 (0.4 nozzle)", vendor: "Creality",
                          model: "Creality K1", nozzleDiameter: 0.4),
        ]
        let processes = ["0.12mm Fine @Creality Ender3 Pro", "0.20mm Standard @Creality Ender3 Pro",
                         "0.24mm Draft @Creality Ender3 Pro"].map { ProfileChoice(id: $0, name: $0) }
        let filaments = ["Creality Generic PLA", "Generic PETG @System", "Generic PLA @System", "Generic TPU @System"]
            .map { ProfileChoice(id: $0, name: $0) }
        return SlicerProfiles(
            printers: printers,
            processesByPrinter: Dictionary(uniqueKeysWithValues: printers.map { ($0.id, processes) }),
            filamentsByPrinter: Dictionary(uniqueKeysWithValues: printers.map { ($0.id, filaments) }))
    }()

    static func record(model: String? = nil, profile: String? = nil, nozzle: Double? = nil, material: String? = nil) -> PrinterRecord {
        PrinterRecord(name: "Ender", connection: .init(connector: ConnectorID("moonraker"), address: "printer.local"),
                      machine: PrinterKit.MachineDefinition(model: model, profile: profile),
                      hardware: HardwareSnapshot(nozzleDiameter: nozzle, loadedMaterial: material))
    }

    @Test func noPrinterStartsOnTheEnder3ProWithStandardPLA() throws {
        let selection = try #require(ProfileMatching.selection(in: Self.orcaLike, record: nil))
        #expect(selection.printer == "Creality Ender-3 Pro 0.4 nozzle")
        #expect(selection.process == "0.20mm Standard @Creality Ender3 Pro")
        #expect(selection.filament == "Generic PLA @System")
    }

    @Test func savedPrinterProposesItsMachineNozzleAndMaterial() throws {
        let selection = try #require(ProfileMatching.selection(
            in: Self.orcaLike, record: Self.record(model: "Ender-3 Pro", nozzle: 0.6, material: "PETG")))
        #expect(selection.printer == "Creality Ender-3 Pro 0.6 nozzle")
        #expect(selection.filament == "Generic PETG @System")
    }

    @Test func recordedEngineProfileWins() throws {
        let selection = try #require(ProfileMatching.selection(
            in: Self.orcaLike, record: Self.record(model: "Ender-3 Pro", profile: "Creality K1 (0.4 nozzle)")))
        #expect(selection.printer == "Creality K1 (0.4 nozzle)")
    }

    @Test func exactModelBeatsALongerOne() {
        let printer = ProfileMatching.printer(in: Self.orcaLike, record: Self.record(model: "ender 3 pro"))
        #expect(printer?.id == "Creality Ender-3 Pro 0.4 nozzle")
    }

    @Test func choicesStayWhenTheMachineChanges() async throws {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: Self.orcaLike))
        await model.loadProfiles()
        model.selection?.process = "0.12mm Fine @Creality Ender3 Pro"
        model.selection?.printer = "Creality K1 (0.4 nozzle)"
        #expect(model.selection?.process == "0.12mm Fine @Creality Ender3 Pro")
        #expect(model.selection?.printer == "Creality K1 (0.4 nozzle)")
    }

    @Test(arguments: [("Generic PETG @System", "PETG"), ("Creality Generic PLA", "PLA"), ("Generic PLA+ @System", "PLA"),
                      ("Bambu PA-CF", "PA"), ("Mystery", nil)] as [(String, String?)])
    func materialFromAFilamentName(name: String, material: String?) {
        #expect(PlateHandOff.material(in: name) == material)
    }

    // MARK: A slice with G-code

    @Test func sliceWritesItsRecordAndSavesIntoTheIteration() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("project-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let modelFile = root.appendingPathComponent("Bracket/v2 taller/stl/bracket.stl")
        try FileManager.default.createDirectory(at: modelFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        let destination = SliceDestination(location: .onThisDevice(root), modelFile: modelFile)
        #expect(destination.folder.lastPathComponent == "v2 taller")

        let printer = Self.record(model: "Ender-3 Pro", nozzle: 0.4, material: "PLA")
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: Self.orcaLike), printer: printer,
                                        destination: destination, checker: FakeChecker(findings: []))
        await model.loadProfiles()
        model.addTestCube()
        model.settings.layerHeight = 0.16
        model.startSlice()
        await model.waitForSlice()

        let result = try #require(model.result)
        #expect(model.hasGCode)
        #expect(model.printBlocker == nil)
        #expect(model.check == GCodeCheck(findings: []))
        let saved = try #require(model.savedFolder)
        #expect(saved.deletingLastPathComponent().lastPathComponent == "slices")
        #expect(saved.lastPathComponent.contains("_fakeslicer-1.0_0.20-standard_generic-pla"))
        for name in ["model.gcode", "slice.json", "hardware.md"] {
            #expect(FileManager.default.fileExists(atPath: saved.appendingPathComponent(name).path), "\(name)")
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let record = try decoder.decode(SliceRecord.self, from: Data(contentsOf: saved.appendingPathComponent("slice.json")))
        #expect(record.engine.id == "fakeslicer")
        #expect(record.slicerKit.version == "0.0.1")
        #expect(record.profiles.map(\.kind) == ["printer", "process", "filament"])
        #expect(record.settingsHash == result.provenance?.settingsHash)
        #expect(record.common == CommonSettings(layerHeight: 0.16))
        #expect(record.printer?.hardware.loadedMaterial == "PLA")
        #expect(record.gcode == "model.gcode")
        let hardware = try String(contentsOf: saved.appendingPathComponent("hardware.md"), encoding: .utf8)
        #expect(hardware.contains("Material: PLA"))
        #expect(model.gcodeFilename.hasSuffix(".gcode"))

        model.editor.nudge(dx: 5, dy: 0)
        #expect(model.printBlocker != nil)  // stale: slice again before printing
    }

    @Test func failingCheckBlocksPrint() async throws {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: Self.orcaLike), checker: FakeChecker(findings: [
            .init(severity: .failure, rule: "inside_bed", message: "Extrudes outside the bed", line: 12),
        ]))
        await model.loadProfiles()
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()
        #expect(model.check?.isPassing == false)
        #expect(model.printBlocker != nil)
    }

    @Test func changedSettingsMakeTheResultStale() async throws {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: Self.orcaLike))
        await model.loadProfiles()
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()
        #expect(!model.resultIsStale)
        model.settings.infillDensity = 40
        #expect(model.resultIsStale)
        model.settings = CommonSettings()
        #expect(!model.resultIsStale)
        model.selection?.process = "0.12mm Fine @Creality Ender3 Pro"
        #expect(model.resultIsStale)
    }

    // MARK: SlicerKit

    @Test func objectsGoToTheEngineRelativeToTheBedsCenter() {
        var plate = ModelViewer.Plate()  // Ender-3 Pro: 235 × 235
        plate.objects = [PlateObject(name: "Cube", mesh: .box(size: [20, 20, 20]),
                                     transform: ObjectTransform(position: [127.5, 117.5, 10], scale: [2, 2, 2]))]
        let models = EngineSlicer.plate(plate).models
        #expect(models.count == 1)
        #expect(models[0].name == "Cube")
        let c = models[0].transform.columns
        #expect(abs(c[12] - 10) < 1e-4 && abs(c[13]) < 1e-4 && abs(c[14] - 10) < 1e-4)  // 10 mm right of center
        #expect(abs(c[0] - 2) < 1e-6)  // scale carried
    }

    @Test func commonSettingsUseSlicerKitsNames() {
        let common = EngineSlicer.common(CommonSettings(layerHeight: 0.28, infillDensity: 20, supports: .tree))
        #expect(common[.layerHeight] == .millimeters(0.28))
        #expect(common[.infillDensity] == .percent(20))
        #expect(common[.supports] == .choice("tree"))
        #expect(EngineSlicer.common(CommonSettings()).isEmpty)
    }

    @Test func processValuesComeBackThroughTheSchema() {
        let schema = SettingsSchema(version: "1", groups: [.init(id: "g", label: "G", settings: [
            .init(key: "lh", kind: .float, label: "Layer", common: .layerHeight),
            .init(key: "fill", kind: .percent, label: "Fill", common: .infillDensity),
            .init(key: "sup_on", kind: .bool, label: "Supports", common: .supports),
            .init(key: "sup_style", kind: .enumeration,
                  options: [.init(value: "a", label: "A", common: "normal"), .init(value: "b", label: "B", common: "tree")],
                  label: "Style", common: .supports),
        ])])
        let on = EngineSlicer.common(from: ["lh": "0.24", "fill": "15%", "sup_on": "1", "sup_style": "b"], schema: schema)
        #expect(on == CommonSettings(layerHeight: 0.24, infillDensity: 15, supports: .tree))
        let off = EngineSlicer.common(from: ["lh": "0.2", "fill": "20", "sup_on": "0", "sup_style": "b"], schema: schema)
        #expect(off == CommonSettings(layerHeight: 0.2, infillDensity: 20, supports: .off))
        #expect(EngineSlicer.common(from: [:], schema: schema).isEmpty)
    }

    @Test func layerHeightsFollowTheNozzle() {
        #expect(PlateSettingsFormView.layerHeights(nozzle: 0.4) == [0.08, 0.12, 0.16, 0.2, 0.24, 0.28, 0.32])
        #expect(PlateSettingsFormView.layerHeights(nozzle: 0.2).max() == 0.16)
    }

    @Test func guardUsesTheSavedPrintersVolumeAndBlocksColdExtrusion() async throws {
        let printer = PrinterRecord(name: "Ender", connection: .init(connector: ConnectorID("moonraker"), address: "printer.local"),
                                    machine: PrinterKit.MachineDefinition(buildVolume: BuildVolume(x: 235, y: 235, z: 250)),
                                    hardware: HardwareSnapshot(nozzleDiameter: 0.4))
        let configuration = GuardChecker.configuration(for: printer)
        #expect(configuration.maximumZ == 250)
        #expect(configuration.bedShape?.count == 4)
        #expect(configuration.nozzleDiameter == 0.4)

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("cold-\(UUID().uuidString).gcode")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("G28\nG90\nM83\nG1 X10 Y10 Z0.2 F3000\nG1 X50 Y10 E2 F1200\n".utf8).write(to: url)
        let check = try await GuardChecker().check(url, printer: printer)
        #expect(!check.isPassing)
        #expect(check.findings.contains { $0.rule == "heats_before_extruding" && $0.severity == .failure })
    }
}

/// A slicer that writes a few lines of G-code, the number of objects among them, so the parts after
/// the engine can be tested and two plates' files told apart.
struct FakeSlicer: PlateSlicing {
    var profiles: SlicerProfiles
    var name: String { "FakeSlicer" }
    var version: String { "1.0" }
    var isStandIn: Bool { false }
    var unavailableReason: String? { nil }

    func profiles() async throws -> SlicerProfiles { profiles }

    func processValues(for selection: ProfileSelection) async throws -> CommonSettings {
        CommonSettings(layerHeight: 0.2, infillDensity: 15, supports: .normal)
    }

    func slice(_ request: SliceRequest) -> AsyncThrowingStream<SliceEvent, Error> {
        AsyncThrowingStream { continuation in
            do {
                try FileManager.default.createDirectory(at: request.outputFolder, withIntermediateDirectories: true)
                let gcode = request.outputFolder.appendingPathComponent("model.gcode")
                try Data("G28\nG1 Z0.2 F600\n; objects = \(request.plate.objects.count)\n; CONFIG_BLOCK_START\n; layer_height = 0.2\n; CONFIG_BLOCK_END\n".utf8).write(to: gcode)
                continuation.yield(.progress(0.5, "Slicing layers"))
                continuation.yield(.finished(SliceResult(
                    duration: 600, filamentGrams: 3, filamentMeters: 1, layers: 100, slicer: name, slicerVersion: version,
                    warnings: [], gcode: gcode,
                    provenance: SliceProvenance(
                        engineID: "fakeslicer", engineName: name, engineVersion: version, engineRevision: 1,
                        engineLicense: "MPL-2.0", kitVersion: "0.0.1",
                        profiles: [.init(kind: "printer", id: request.profiles.printer, name: request.profiles.printer),
                                   .init(kind: "process", id: request.profiles.process, name: request.profiles.process),
                                   .init(kind: "filament", id: request.profiles.filament, name: request.profiles.filament)],
                        settingsHash: String(repeating: "a", count: 64)),
                    settings: request.settings)))
                continuation.finish()
            } catch {
                continuation.finish(throwing: error)
            }
        }
    }
}

/// A check that answers only when the test says so.
actor SlowChecker: GCodeChecking {
    private var isHeld = true
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func check(_ gcode: URL, printer: PrinterRecord?) async throws -> GCodeCheck {
        if isHeld { await withCheckedContinuation { waiting.append($0) } }
        return GCodeCheck(findings: [])
    }

    func answer() {
        isHeld = false
        waiting.forEach { $0.resume() }
        waiting = []
    }
}

struct FakeChecker: GCodeChecking {
    var findings: [GCodeCheck.Finding]
    func check(_ gcode: URL, printer: PrinterRecord?) async throws -> GCodeCheck { GCodeCheck(findings: findings) }
}
