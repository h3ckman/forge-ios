// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
import ForgeUI
import PrinterKit
@testable import Forge

/// The beta's printing flow at every layout class (forge D-25): Settings › Printers with
/// several printers, Add a printer with printers found and with none found (zeroconf,
/// forge-ios#27), and the preflight before a remote start, ready and blocked (forge D-17).
/// Fake printers and a fake network only; nothing starts. References are
/// `Snapshots/printing-*.png`.
@Suite("Printing flow snapshots", .serialized) @MainActor
struct PrintingFlowSnapshotTests {
    typealias Case = PrinterSetupSnapshotTests.Case

    /// Nothing announces itself.
    private struct EmptyNetwork: PrinterDiscovery {
        func printers() -> AsyncStream<[DiscoveredPrinter]> { AsyncStream { _ in } }
        func updates() -> AsyncStream<DiscoveryUpdate> { AsyncStream { $0.yield(DiscoveryUpdate(access: .allowed)) } }
    }

    private func snapshot(_ view: some View, _ c: Case, _ name: String) async throws {
        let view = view
            .environment(\.workspaceLayout, c.layout)
            .environment(\.dynamicTypeSize, c.accessibilityText ? .accessibility3 : .large)
        let image = try await WorkspaceSnapshotTests.render(view, size: c.size, regular: c.regular)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "printing-\(name)-\(c.name)")
    }

    @Test("Settings › Printers with two saved printers", arguments: PrinterSetupSnapshotTests.cases)
    func list(_ c: Case) async throws {
        let library = PrinterLibrary(records: [.previewEnder, .previewOcto], selectedID: PrinterRecord.previewEnder.id)
        try await snapshot(NavigationStack { PrinterListView(library: library, discovery: EmptyNetwork()) }, c, "list")
    }

    @Test("Add a printer with printers on the network", arguments: PrinterSetupSnapshotTests.cases)
    func found(_ c: Case) async throws {
        let view = NavigationStack { AddPrinterView(library: PrinterLibrary(records: []), discovery: PreviewDiscovery()) {} }
        try await snapshot(view, c, "found")
    }

    @Test("Add a printer when none is found: the zeroconf explanation and manual entry", arguments: PrinterSetupSnapshotTests.cases)
    func noneFound(_ c: Case) async throws {
        let view = NavigationStack { AddPrinterView(library: PrinterLibrary(records: []), discovery: EmptyNetwork(), patience: .zero) {} }
        try await snapshot(view, c, "none-found")
    }

    @Test("The preflight on a ready printer: only the person's checks left", arguments: PrinterSetupSnapshotTests.cases)
    func preflightReady(_ c: Case) async throws {
        let store = try await connected(TestPrinter(snapshot: .idleCold))
        try await snapshot(preflight(store, requirements: PrintRequirements(nozzleDiameter: 0.4, material: "PLA", bedWidth: 200, bedDepth: 200)), c, "preflight-ready")
    }

    @Test("The preflight on a busy printer with the wrong nozzle: blocked", arguments: PrinterSetupSnapshotTests.cases)
    func preflightBlocked(_ c: Case) async throws {
        let store = try await connected(TestPrinter(snapshot: .printingWarm))
        try await snapshot(preflight(store, requirements: PrintRequirements(nozzleDiameter: 0.6, material: "PETG", bedWidth: 200, bedDepth: 200)), c, "preflight-blocked")
    }

    private func preflight(_ store: PrinterStore, requirements: PrintRequirements) -> some View {
        NavigationStack {
            PreflightSheet(store: store, record: .previewEnder, filename: "benchy_0.4n_PLA.gcode", data: Data("G28\n".utf8), requirements: requirements)
        }
    }

    private func connected(_ printer: TestPrinter) async throws -> PrinterStore {
        let store = PrinterStore()
        store.attach(printer, address: "forge-pi.local")
        for _ in 0..<100 where store.link != .connected || store.snapshot.firmware == .unknown {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(store.link == .connected)
        return store
    }
}

/// A printer with a fixed state and no camera (a camera would load a picture over the network).
actor TestPrinter: PrinterConnection, FileUploading, JobControlling, EmergencyStopping {
    let identity = PrinterIdentity(connector: ConnectorID("test"), printerModel: "Ender-3 Pro", firmware: "Klipper v0.12")
    let capabilities: Set<PrinterCapability> = [.fileUploading, .jobControlling, .emergencyStopping]
    private(set) var connectionState: ConnectionState = .disconnected
    let currentSnapshot: PrinterSnapshot
    private(set) var uploaded: [String] = []
    private(set) var started: [String] = []
    private(set) var stops = 0
    private var startError: PrinterError?

    init(snapshot: PrinterSnapshot, startError: PrinterError? = nil) {
        currentSnapshot = snapshot
        self.startError = startError
    }

    func connect() async throws { connectionState = .connected }
    func disconnect() async { connectionState = .disconnected }
    func snapshots() async -> AsyncStream<PrinterSnapshot> {
        let snapshot = currentSnapshot
        return AsyncStream { $0.yield(snapshot) }
    }
    func events() async -> AsyncStream<PrinterEvent> { AsyncStream { _ in } }
    func files() async throws -> [RemoteFile] { [] }
    func upload(_ data: Data, filename: String, options: UploadOptions) async throws -> UploadResult {
        uploaded.append(filename)
        return UploadResult(file: RemoteFile(path: filename))
    }
    func deleteFile(_ path: String) async throws {}
    func startPrint(_ path: String) async throws {
        if let startError { throw startError }
        started.append(path)
    }
    func pausePrint() async throws {}
    func resumePrint() async throws {}
    func cancelPrint() async throws {}
    func emergencyStop() async throws { stops += 1 }
}

extension PrinterSnapshot {
    static let idleCold = PrinterSnapshot(
        firmware: .ready,
        heaters: [
            Heater(id: "extruder", role: .nozzle(0), name: "extruder", actual: 22, target: 0),
            Heater(id: "heater_bed", role: .bed, name: "heater_bed", actual: 21, target: 0),
        ],
        job: PrintJob(state: .idle)
    )
    static let printingWarm = PrinterSnapshot(
        firmware: .ready,
        heaters: [
            Heater(id: "extruder", role: .nozzle(0), name: "extruder", actual: 209, target: 210),
            Heater(id: "heater_bed", role: .bed, name: "heater_bed", actual: 60, target: 60),
        ],
        job: PrintJob(state: .printing, file: "other.gcode")
    )
}
