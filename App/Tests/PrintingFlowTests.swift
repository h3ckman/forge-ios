// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import PrinterKit
@testable import Forge

/// Upload, upload and print, and the emergency stop through the Printer tab's store, on fake
/// printers (forge D-17, D-39). Nothing here talks to a real printer.
@Suite("Printing flow") @MainActor
struct PrintingFlowTests {
    private func connected(_ printer: TestPrinter) async throws -> PrinterStore {
        let store = PrinterStore()
        store.attach(printer, address: "forge-pi.local")
        for _ in 0..<100 where store.link != .connected || store.snapshot.firmware == .unknown {
            try await Task.sleep(for: .milliseconds(20))
        }
        try #require(store.link == .connected)
        return store
    }

    private func clearance(_ store: PrinterStore) throws -> Clearance {
        let preflight = store.preflight(machine: nil, hardware: nil, requirements: PrintRequirements())
        return try #require(preflight.clearance(confirmed: Set(preflight.needsPerson)))
    }

    @Test("Upload without starting sends the file and starts nothing")
    func uploadOnly() async throws {
        let printer = TestPrinter(snapshot: .idleCold)
        let store = try await connected(printer)
        let result = try #require(await store.send(Data("G28\n".utf8), filename: "cube.gcode"))
        #expect(!result.printStarted)
        #expect(await printer.uploaded == ["cube.gcode"])
        #expect(await printer.started.isEmpty)
    }

    @Test("Upload and print starts only with a clearance from a confirmed preflight")
    func uploadAndPrint() async throws {
        let printer = TestPrinter(snapshot: .idleCold)
        let store = try await connected(printer)
        let preflight = store.preflight(machine: nil, hardware: nil, requirements: PrintRequirements())
        #expect(preflight.clearance(confirmed: []) == nil, "the bed and filament checks need the person")
        let result = try #require(await store.uploadAndPrint(Data("G28\n".utf8), filename: "cube.gcode", clearance: try clearance(store)))
        #expect(result.printStarted)
        #expect(await printer.started == ["cube.gcode"])
    }

    @Test("A busy printer blocks the preflight: no clearance")
    func busyBlocks() async throws {
        let store = try await connected(TestPrinter(snapshot: .printingWarm))
        let preflight = store.preflight(machine: nil, hardware: nil, requirements: PrintRequirements())
        #expect(preflight.isBlocked)
        #expect(preflight.clearance(confirmed: Set(PreflightCheck.ID.allCases)) == nil)
    }

    @Test("A refused start says the file is on the printer and what to do")
    func refusedStart() async throws {
        let printer = TestPrinter(snapshot: .idleCold, startError: .notAllowed("Printer not ready"))
        let store = try await connected(printer)
        #expect(await store.uploadAndPrint(Data("G28\n".utf8), filename: "cube.gcode", clearance: try clearance(store)) == nil)
        let message = try #require(store.lastError)
        #expect(message.contains("cube.gcode"))
        #expect(message.contains("start it from the printer"))
        #expect(await printer.started.isEmpty)
    }

    @Test("The emergency stop goes to the connection's immediate stop")
    func emergencyStop() async throws {
        let printer = TestPrinter(snapshot: .printingWarm)
        let store = try await connected(printer)
        #expect(store.can(.emergencyStopping))
        await store.emergencyStop()
        #expect(await printer.stops == 1)
    }

    @Test("Error text says what to do")
    func errorText() {
        #expect(PrinterErrorText.connecting(PrinterError.unauthorized("x")).contains("Settings › Printers"))
        #expect(PrinterErrorText.connecting(PrinterError.transport("refused")).contains("same network"))
        #expect(PrinterErrorText.uploading(PrinterError.http(status: 507, message: "")).contains("Delete old files"))
        #expect(PrinterErrorText.starting(PrintStartError.uploadFailed(.checksumMismatch("x"))).hasPrefix("Nothing was sent"))
        let notReady = PrinterErrorText.starting(PrintStartError.noLongerReady(.busy(.printing), uploadedAs: "forge/cube.gcode"))
        #expect(notReady.contains("forge/cube.gcode"))
        #expect(notReady.contains("Nothing started"))
    }
}
