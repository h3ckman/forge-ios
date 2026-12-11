// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
import ForgeUI
import PrinterKit
@testable import Forge

/// Setting up a printer at every layout class (forge D-25): the Printer tab with no printer,
/// Add a printer while Local Network access is blocked, and the new printer form.
/// References are `Snapshots/printer-setup-*.png`.
@Suite("Printer setup snapshots", .serialized) @MainActor
struct PrinterSetupSnapshotTests {
    struct Case: CustomTestStringConvertible, Sendable {
        let name: String
        let size: CGSize
        let regular: Bool
        var layout: WorkspaceLayout
        var accessibilityText = false
        var testDescription: String { name }
    }

    nonisolated static let cases: [Case] = [
        Case(name: "compact", size: CGSize(width: 393, height: 852), regular: false, layout: .compact),
        Case(name: "medium", size: CGSize(width: 744, height: 1133), regular: true, layout: .medium),
        Case(name: "expanded", size: CGSize(width: 1180, height: 820), regular: true, layout: .expanded),
        Case(name: "large", size: CGSize(width: 1366, height: 1024), regular: true, layout: .large),
        Case(name: "compact-ax", size: CGSize(width: 393, height: 852), regular: false, layout: .compact, accessibilityText: true),
    ]

    private struct Blocked: PrinterDiscovery {
        func printers() -> AsyncStream<[DiscoveredPrinter]> { AsyncStream { _ in } }
        func updates() -> AsyncStream<DiscoveryUpdate> { AsyncStream { $0.yield(DiscoveryUpdate(access: .blocked)) } }
    }

    private func snapshot(_ view: some View, _ c: Case, _ name: String) async throws {
        let view = view
            .environment(\.workspaceLayout, c.layout)
            .environment(\.dynamicTypeSize, c.accessibilityText ? .accessibility3 : .large)
        let image = try await WorkspaceSnapshotTests.render(view, size: c.size, regular: c.regular)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "printer-setup-\(name)-\(c.name)")
    }

    @Test("The Printer tab with no printer", arguments: cases)
    func noPrinter(_ c: Case) async throws {
        let store = PrinterStore()
        store.attach(ExportConnection(folder: ExportStaging.folder), address: "")
        for _ in 0..<50 where !store.isExportOnly { try await Task.sleep(for: .milliseconds(20)) }
        #expect(store.isExportOnly)
        try await snapshot(NavigationStack { PrinterDashboard(store: store).navigationTitle("Printer") }, c, "none")
    }

    @Test("Add a printer while Local Network access is blocked", arguments: cases)
    func blocked(_ c: Case) async throws {
        let view = NavigationStack { AddPrinterView(library: PrinterLibrary(records: []), discovery: Blocked()) {} }
        try await snapshot(view, c, "blocked")
    }

    @Test("The new printer form", arguments: cases)
    func form(_ c: Case) async throws {
        let record = PrinterRecord(name: "", connection: .init(connector: .moonraker, address: "http://192.0.2.10:7125"))
        let view = NavigationStack { PrinterRecordForm(library: PrinterLibrary(records: []), record: record, isNew: true) }
        try await snapshot(view, c, "form")
    }
}
