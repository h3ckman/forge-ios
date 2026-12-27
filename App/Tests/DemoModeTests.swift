// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import GCodeKit
import ModelViewer
import PrinterKit
import ProjectFormat
@testable import Forge

@Suite("Demo mode") @MainActor struct DemoModeTests {
    @Test func samplesAreWrittenOnceWithTheirLicence() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("demo-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try DemoContent.write(to: root)
        let vase = root.appendingPathComponent("Twisted Vase")
        let manifest = try JSONDecoder.forge.decode(ForgeProjectFile.self, from: Data(contentsOf: vase.appendingPathComponent("forge.json")))
        #expect(manifest.sources?.first?.license == "CC BY-NC-SA 4.0")
        #expect(manifest.sources?.first?.author == "Thingforge")
        for model in ["Twisted Vase/Twisted Vase.stl", "Desk Gear/Desk Gear.stl", "Calibration Cube/Calibration Cube.stl"] {
            let objects = try MeshImport.read(contentsOf: root.appendingPathComponent(model))
            #expect(!objects.isEmpty, "\(model)")
        }
        let slices = try FileManager.default.contentsOfDirectory(atPath: vase.appendingPathComponent("slices").path)
        #expect(slices.count == 1)
        let slice = vase.appendingPathComponent("slices").appendingPathComponent(try #require(slices.first))
        #expect(FileManager.default.fileExists(atPath: slice.appendingPathComponent("slice.json").path))

        let metadata = try GCodeDocument.metadata(contentsOf: slice.appendingPathComponent(DemoPrinter.sampleFile))
        #expect(metadata.layerCount == DemoPrinter.sampleLayers)
        #expect(metadata.estimatedDuration == .seconds(DemoPrinter.sampleDuration))
        #expect(metadata.largestThumbnail != nil)
        #expect((metadata.filamentGrams ?? 0) > 5)

        // A second write leaves what's there.
        let marker = try FileManager.default.attributesOfItem(atPath: vase.appendingPathComponent("Twisted Vase.stl").path)[.creationDate] as? Date
        try DemoContent.write(to: root)
        let again = try FileManager.default.attributesOfItem(atPath: vase.appendingPathComponent("Twisted Vase.stl").path)[.creationDate] as? Date
        #expect(marker == again)
    }

    @Test func simulatedPrinterPrintsPausesAndStops() async throws {
        let printer = DemoPrinter()
        try await printer.connect()
        defer { Task { await printer.disconnect() } }
        var snapshot = await printer.currentSnapshot
        #expect(snapshot.job?.state == .printing)
        #expect(snapshot.job?.file == DemoPrinter.sampleFile)
        #expect(abs((snapshot.progress ?? 0) - DemoPrinter.sampleStart) < 0.01)
        #expect(snapshot.heater(role: .nozzle(0))?.target == 210)
        #expect(abs((snapshot.heater(role: .nozzle(0))?.actual ?? 0) - 210) < 1)

        try await printer.pausePrint()
        #expect(await printer.currentSnapshot.job?.state == .paused)
        try await printer.resumePrint()
        #expect(await printer.currentSnapshot.job?.state == .printing)

        try await printer.emergencyStop()
        snapshot = await printer.currentSnapshot
        #expect(!snapshot.firmware.isReady)
        #expect(snapshot.job?.state == .error)
        await #expect(throws: PrinterError.self) { try await printer.startPrint(DemoPrinter.sampleFile) }
        #expect(await printer.recoveryActions == [.firmwareRestart])
        try await printer.perform(.firmwareRestart)

        let result = try await printer.upload(Data("G28\n".utf8), filename: "new.gcode", options: UploadOptions(startPrint: true))
        #expect(result.printStarted)
        snapshot = await printer.currentSnapshot
        #expect(snapshot.job?.file == "new.gcode")
        #expect(snapshot.job?.state == .printing)
        #expect(try await printer.files().first?.path == "new.gcode")
    }

    @Test func turningDemoModeOnAndOffRestoresThePrinters() throws {
        let defaults = UserDefaults(suiteName: "demo.test.\(UUID().uuidString)")!
        let own = PrinterRecord(name: "Ender", connection: .init(connector: .moonraker, address: "ender.local"))
        let library = PrinterLibrary(records: [own], selectedID: own.id)
        let projects = ProjectsStore()
        let demo = DemoMode(defaults: defaults, arguments: [])
        #expect(!demo.isOn)

        demo.isOn = true
        demo.apply(library: library, projects: projects)
        #expect(library.selected?.id == DemoMode.printerID)
        #expect(library.records.count == 2)
        #expect(projects.showsSamples)

        demo.isOn = false
        demo.apply(library: library, projects: projects)
        #expect(library.records == [own])
        #expect(library.selected?.id == own.id)
        #expect(!projects.showsSamples)
    }

    @Test("A simulated printer saved by an earlier version gets the model the slicer knows; one a person set stays",
          arguments: [(nil, "Ender-3 Pro"), ("Simulated printer", "Ender-3 Pro"), ("CR-10", "CR-10")] as [(String?, String)])
    func earlierDemoPrinter(saved: String?, model: String) {
        var earlier = DemoMode.printerRecord
        earlier.machine.model = saved
        let library = PrinterLibrary(records: [earlier], selectedID: earlier.id)
        let demo = DemoMode(defaults: UserDefaults(suiteName: "demo.test.\(UUID().uuidString)")!, arguments: [])
        demo.isOn = true
        demo.apply(library: library, projects: ProjectsStore())
        #expect(library.records.map(\.machine.model) == [model])
    }

    @Test func connectorMakesTheSimulatedPrinter() throws {
        let connection = try PrinterConnectors.makeConnection(for: DemoMode.printerRecord, appVersion: "test")
        #expect(connection is DemoPrinter)
    }
}

/// Every sample model slices with the real engine, so App Review can slice any of them.
@Suite("Demo samples slice", .timeLimit(.minutes(10))) @MainActor struct DemoSamplesSliceTests {
    @Test(arguments: ["Twisted Vase", "Desk Gear", "Calibration Cube"])
    func sampleSlices(_ name: String) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("demo-slice-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try DemoContent.write(to: root)
        let model = WorkspaceModel.test(slicer: SlicerEngines.default, printer: DemoMode.printerRecord)
        await model.loadProfiles()
        await model.importFiles([root.appendingPathComponent("\(name)/\(name).stl")])
        model.startSlice()
        await model.waitForSlice()
        guard case .done(let result) = model.slice else {
            Issue.record("\(name) not sliced: \(model.slice)")
            return
        }
        #expect(result.layers > 10)
    }
}


/// What demo mode added with the UI overhaul: a scan, a draft and a print history.
@Suite("Demo mode, the overhaul's samples") @MainActor struct DemoModeOverhaulTests {
    @Test func theScanIsWrittenBesideTheOriginalSamples() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("demo-scan-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try DemoContent.write(to: root)
        try DemoContent.writeScanSample(to: root)

        let project = root.appendingPathComponent(DemoContent.scanProjectName)
        let manifest = try JSONDecoder.forge.decode(ForgeProjectFile.self, from: Data(contentsOf: project.appendingPathComponent("forge.json")))
        let capture = try #require(manifest.captures.first)
        #expect(capture.hasPrefix("captures/"))
        let record = try JSONDecoder.forge.decode(CaptureRecord.self,
                                                  from: Data(contentsOf: project.appendingPathComponent("\(capture)/capture.json")))
        #expect(record.goal == .scan)
        #expect(!record.isEmpty)
        let objects = try MeshImport.read(contentsOf: project.appendingPathComponent("v1/\(DemoContent.scanProjectName).stl"))
        #expect(!objects.isEmpty)
        // The original samples and their version stay as they were.
        #expect(try String(contentsOf: root.appendingPathComponent(".samples-version"), encoding: .utf8) == String(DemoContent.version))
    }

    @Test func theDraftHasADescriptionAndMeasurements() {
        let draft = DemoContent.draft()
        #expect(!draft.isEmpty)
        #expect(draft.goal == .part)
        #expect(draft.record.dimensions.count == 2)
    }

    @Test func theHistoryIsListed() async throws {
        let printer = DemoPrinter()
        #expect(await printer.capabilities.contains(.jobHistory))
        let jobs = try await printer.history(limit: 10)
        #expect(jobs.count == 3)
        #expect(jobs.contains { $0.state == .complete })
        #expect(jobs.contains { $0.state == .cancelled })
        #expect(jobs.map { $0.ended ?? .distantPast } == jobs.map { $0.ended ?? .distantPast }.sorted(by: >))
        #expect(try await printer.history(limit: 1).count == 1)
    }
}
