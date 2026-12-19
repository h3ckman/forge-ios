// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
import ForgeUI
import PrinterKit
@testable import Forge

/// Setting up a printer (forge D-25; `docs/ui/snapshot-tests.md`): the Printer tab with no printer,
/// Add a printer while Local Network access is blocked, and the new printer form.
/// References are `Snapshots/printer-setup-*.png`.
@Suite("Printer setup snapshots", .serialized) @MainActor
struct PrinterSetupSnapshotTests {
    private struct Blocked: PrinterDiscovery {
        func printers() -> AsyncStream<[DiscoveredPrinter]> { AsyncStream { _ in } }
        func updates() -> AsyncStream<DiscoveryUpdate> { AsyncStream { $0.yield(DiscoveryUpdate(access: .blocked)) } }
    }

    private func snapshot(_ view: some View, _ layout: Snapshot.Layout, _ name: String) async throws {
        let image = try await AppSnapshot.render(view, in: layout)
        try Snapshot.assert(image, named: "printer-setup-\(name)-\(layout.name)")
    }

    @Test("The Printer tab with no printer", arguments: Snapshot.Layout.screen)
    func noPrinter(_ c: Snapshot.Layout) async throws {
        let store = PrinterStore()
        store.attach(ExportConnection(folder: ExportStaging.folder), address: "")
        for _ in 0..<50 where !store.isExportOnly { try await Task.sleep(for: .milliseconds(20)) }
        #expect(store.isExportOnly)
        try await snapshot(NavigationStack { PrinterDashboard(store: store).navigationTitle("Printer") }, c, "none")
    }

    @Test("Add a printer while Local Network access is blocked", arguments: Snapshot.Layout.screen)
    func blocked(_ c: Snapshot.Layout) async throws {
        let view = NavigationStack { AddPrinterView(library: PrinterLibrary(records: []), discovery: Blocked()) {} }
        try await snapshot(view, c, "blocked")
    }

    @Test("The new printer form", arguments: Snapshot.Layout.screen)
    func form(_ c: Snapshot.Layout) async throws {
        let record = PrinterRecord(name: "", connection: .init(connector: .moonraker, address: "http://192.0.2.10:7125"))
        let view = NavigationStack { PrinterRecordForm(library: PrinterLibrary(records: []), record: record, isNew: true) }
        try await snapshot(view, c, "form")
    }
}
