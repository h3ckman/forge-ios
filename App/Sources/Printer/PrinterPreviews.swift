// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import SwiftUI
import ForgeUI
import PrinterKit

// The Printer tab at every layout class (D-25) with three printers: one that can do
// everything (with an immediate E-stop), one that only reports its state, and export
// only. Fake connections; nothing leaves the preview.

/// A printing printer with every capability the tab uses.
actor PreviewFullPrinter: PrinterConnection, FileUploading, JobControlling, EmergencyStopping, TemperatureControlling, MacroRunning {
    let identity = PrinterIdentity(connector: ConnectorID("preview"), printerModel: "Ender-3 Pro", firmware: "Klipper v0.12", host: "Moonraker v0.9")
    let capabilities: Set<PrinterCapability> = [.fileUploading, .jobControlling, .emergencyStopping, .temperatureControlling, .macroRunning]
    private(set) var connectionState: ConnectionState = .disconnected
    let currentSnapshot = PrinterSnapshot.previewPrinting(chamber: true)

    func connect() async throws { connectionState = .connected }
    func disconnect() async { connectionState = .disconnected }
    func snapshots() async -> AsyncStream<PrinterSnapshot> { .just(currentSnapshot) }
    func events() async -> AsyncStream<PrinterEvent> { AsyncStream { _ in } }

    func files() async throws -> [RemoteFile] { [RemoteFile(path: "cube.gcode")] }
    func upload(_ data: Data, filename: String, options: UploadOptions) async throws -> UploadResult { UploadResult(file: RemoteFile(path: filename)) }
    func deleteFile(_ path: String) async throws {}
    func startPrint(_ path: String) async throws {}
    func pausePrint() async throws {}
    func resumePrint() async throws {}
    func cancelPrint() async throws {}
    func emergencyStop() async throws {}
    func setTargetTemperature(_ celsius: Double, for heater: Heater.ID) async throws {}
    func macros() async throws -> [Macro] { [] }
    func runMacro(_ name: String, parameters: [String: String]) async throws {}
    var recoveryActions: [RecoveryAction] { [.firmwareRestart] }
    func perform(_ action: RecoveryAction) async throws {}
}

/// A printer that only reports its state: no controls, no E-stop, no uploads.
actor PreviewReadOnlyPrinter: PrinterConnection {
    let identity = PrinterIdentity(connector: ConnectorID("preview-read-only"))
    let capabilities: Set<PrinterCapability> = []
    private(set) var connectionState: ConnectionState = .disconnected
    let currentSnapshot = PrinterSnapshot.previewPrinting(chamber: false)

    func connect() async throws { connectionState = .connected }
    func disconnect() async { connectionState = .disconnected }
    func snapshots() async -> AsyncStream<PrinterSnapshot> { .just(currentSnapshot) }
    func events() async -> AsyncStream<PrinterEvent> { AsyncStream { _ in } }
}

extension PrinterSnapshot {
    static func previewPrinting(chamber: Bool) -> PrinterSnapshot {
        var heaters = [
            Heater(id: "nozzle", role: .nozzle(0), name: "extruder", actual: 209.6, target: 210),
            Heater(id: "bed", role: .bed, name: "bed", actual: 60.1, target: 60),
        ]
        if chamber { heaters.append(Heater(id: "chamber", role: .chamber, name: "chamber", actual: 31, target: 0)) }
        return PrinterSnapshot(
            firmware: .ready,
            heaters: heaters,
            job: PrintJob(state: .printing, file: "benchy_0.2mm_PLA+.gcode", elapsed: 1900, printingTime: 1800, layer: 42, layerCount: 240),
            progress: 0.37
        )
    }
}

extension AsyncStream where Element == PrinterSnapshot {
    /// One element, then open until dropped.
    static func just(_ snapshot: PrinterSnapshot) -> AsyncStream<PrinterSnapshot> {
        AsyncStream { $0.yield(snapshot) }
    }
}

private enum PreviewPrinter { case full, readOnly, exportOnly }

private struct PrinterPreview: View {
    let printer: PreviewPrinter
    let layout: WorkspaceLayout
    @State private var store = PrinterStore()

    init(_ printer: PreviewPrinter, _ layout: WorkspaceLayout) {
        self.printer = printer
        self.layout = layout
    }

    var body: some View {
        NavigationStack {
            PrinterDashboard(store: store).navigationTitle("Printer")
        }
        .environment(\.workspaceLayout, layout)
        .task {
            switch printer {
            case .full: store.attach(PreviewFullPrinter(), address: "forge-pi.local")
            case .readOnly: store.attach(PreviewReadOnlyPrinter(), address: "printer.local")
            case .exportOnly: store.attach(ExportConnection(folder: ExportStaging.folder), address: "")
            }
        }
    }
}

#Preview("Full · compact") { PrinterPreview(.full, .compact) }
#Preview("Full · medium") { PrinterPreview(.full, .medium) }
#Preview("Full · expanded") { PrinterPreview(.full, .expanded) }
#Preview("Full · large") { PrinterPreview(.full, .large) }
#Preview("Full · compact · AX text") { PrinterPreview(.full, .compact).dynamicTypeSize(.accessibility3) }
#Preview("Read-only · compact") { PrinterPreview(.readOnly, .compact) }
#Preview("Read-only · medium") { PrinterPreview(.readOnly, .medium) }
#Preview("Read-only · expanded") { PrinterPreview(.readOnly, .expanded) }
#Preview("Read-only · large") { PrinterPreview(.readOnly, .large) }
#Preview("Export only · compact") { PrinterPreview(.exportOnly, .compact) }
#Preview("Export only · medium") { PrinterPreview(.exportOnly, .medium) }
#Preview("Export only · expanded") { PrinterPreview(.exportOnly, .expanded) }
#Preview("Export only · large") { PrinterPreview(.exportOnly, .large) }
#Preview("Export only · compact · AX text") { PrinterPreview(.exportOnly, .compact).dynamicTypeSize(.accessibility3) }
#endif
