// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import SwiftUI
import ForgeUI
import PrinterKit

// Settings › Printers and the preflight at every layout class (D-25), with fake printers
// and a fake network. Nothing leaves the preview, and nothing starts.

/// A network with a Klipper printer, an OctoPrint, and a PrusaLink Forge can't talk to yet.
struct PreviewDiscovery: PrinterDiscovery {
    func printers() -> AsyncStream<[DiscoveredPrinter]> {
        AsyncStream {
            $0.yield(DiscoveredPrinter.merge([
                ServiceAnnouncement(name: "Moonraker @ forge-pi", service: .moonraker, host: "192.0.2.10", port: 7125),
                ServiceAnnouncement(name: "OctoPrint instance on octopi", service: .octoPrint, host: "192.0.2.11", port: 80, txt: ["path": "/"]),
                ServiceAnnouncement(name: "PrusaLink at mk3s", service: .prusaLink, host: "192.0.2.12", port: 80),
            ]))
        }
    }
}

extension PrinterRecord {
    static let previewEnder = PrinterRecord(
        name: "Ender", connection: .init(connector: .moonraker, address: "forge-pi.local"),
        machine: MachineDefinition(model: "Ender-3 Pro", buildVolume: BuildVolume(x: 235, y: 235, z: 250), gcodeFlavor: "klipper"),
        hardware: HardwareSnapshot(nozzleDiameter: 0.4, nozzleMaterial: "Brass", loadedMaterial: "PLA", buildPlate: "Textured PEI")
    )
    static let previewOcto = PrinterRecord(name: "Workshop", connection: .init(connector: .octoPrint, address: "octopi.local"))
}

/// An idle, cold printer with a camera: the preflight needs only the person's checks.
actor PreviewIdlePrinter: PrinterConnection, FileUploading, JobControlling, Webcams {
    let identity = PrinterIdentity(connector: ConnectorID("preview"), printerModel: "Ender-3 Pro", firmware: "Klipper v0.12")
    let capabilities: Set<PrinterCapability> = [.fileUploading, .jobControlling, .webcams]
    private(set) var connectionState: ConnectionState = .disconnected
    let currentSnapshot = PrinterSnapshot(
        firmware: .ready,
        heaters: [
            Heater(id: "nozzle", role: .nozzle(0), name: "extruder", actual: 22, target: 0),
            Heater(id: "bed", role: .bed, name: "bed", actual: 21, target: 0),
        ],
        job: PrintJob(state: .idle)
    )

    func connect() async throws { connectionState = .connected }
    func disconnect() async { connectionState = .disconnected }
    func snapshots() async -> AsyncStream<PrinterSnapshot> { .just(currentSnapshot) }
    func events() async -> AsyncStream<PrinterEvent> { AsyncStream { _ in } }
    func files() async throws -> [RemoteFile] { [] }
    func upload(_ data: Data, filename: String, options: UploadOptions) async throws -> UploadResult { UploadResult(file: RemoteFile(path: filename)) }
    func deleteFile(_ path: String) async throws {}
    func startPrint(_ path: String) async throws {}
    func pausePrint() async throws {}
    func resumePrint() async throws {}
    func cancelPrint() async throws {}
    func webcams() async throws -> [Webcam] { [Webcam(name: "Bed", snapshotURL: URL(string: "http://192.0.2.10/webcam/?action=snapshot"))] }
}

private struct PrinterListPreview: View {
    let layout: WorkspaceLayout
    @State private var library = PrinterLibrary(records: [.previewEnder, .previewOcto])

    var body: some View {
        NavigationStack { PrinterListView(library: library, discovery: PreviewDiscovery()) }
            .environment(\.workspaceLayout, layout)
    }
}

private struct AddPrinterPreview: View {
    let layout: WorkspaceLayout
    @State private var library = PrinterLibrary(records: [])

    var body: some View {
        NavigationStack { AddPrinterView(library: library, discovery: PreviewDiscovery()) {} }
            .environment(\.workspaceLayout, layout)
    }
}

private struct RecordFormPreview: View {
    let layout: WorkspaceLayout
    @State private var library = PrinterLibrary(records: [.previewEnder])

    var body: some View {
        NavigationStack { PrinterRecordForm(library: library, record: .previewEnder, isNew: false) }
            .environment(\.workspaceLayout, layout)
    }
}

private struct PreflightPreview: View {
    enum Printer { case idle, busy }
    let printer: Printer
    let layout: WorkspaceLayout
    @State private var store = PrinterStore()

    var body: some View {
        NavigationStack {
            PreflightSheet(
                store: store, record: .previewEnder, filename: "benchy_0.6n_PETG.gcode", data: Data(),
                requirements: PrintRequirements(nozzleDiameter: printer == .idle ? 0.4 : 0.6, bedWidth: 235, bedDepth: 235)
            )
        }
        .environment(\.workspaceLayout, layout)
        .task {
            switch printer {
            case .idle: store.attach(PreviewIdlePrinter(), address: "forge-pi.local")
            case .busy: store.attach(PreviewFullPrinter(), address: "forge-pi.local")
            }
        }
    }
}

#Preview("Printers · compact") { PrinterListPreview(layout: .compact) }
#Preview("Printers · medium") { PrinterListPreview(layout: .medium) }
#Preview("Printers · expanded") { PrinterListPreview(layout: .expanded) }
#Preview("Printers · large") { PrinterListPreview(layout: .large) }
#Preview("Printers · compact · AX text") { PrinterListPreview(layout: .compact).dynamicTypeSize(.accessibility3) }
#Preview("Add · compact") { AddPrinterPreview(layout: .compact) }
#Preview("Add · medium") { AddPrinterPreview(layout: .medium) }
#Preview("Add · expanded") { AddPrinterPreview(layout: .expanded) }
#Preview("Add · large") { AddPrinterPreview(layout: .large) }
#Preview("Printer · compact") { RecordFormPreview(layout: .compact) }
#Preview("Printer · medium") { RecordFormPreview(layout: .medium) }
#Preview("Printer · expanded") { RecordFormPreview(layout: .expanded) }
#Preview("Printer · large") { RecordFormPreview(layout: .large) }
#Preview("Printer · compact · AX text") { RecordFormPreview(layout: .compact).dynamicTypeSize(.accessibility3) }
#Preview("Preflight · idle · compact") { PreflightPreview(printer: .idle, layout: .compact) }
#Preview("Preflight · idle · medium") { PreflightPreview(printer: .idle, layout: .medium) }
#Preview("Preflight · idle · expanded") { PreflightPreview(printer: .idle, layout: .expanded) }
#Preview("Preflight · idle · large") { PreflightPreview(printer: .idle, layout: .large) }
#Preview("Preflight · idle · compact · AX text") { PreflightPreview(printer: .idle, layout: .compact).dynamicTypeSize(.accessibility3) }
#Preview("Preflight · busy, wrong nozzle · compact") { PreflightPreview(printer: .busy, layout: .compact) }
#Preview("Preflight · busy, wrong nozzle · large") { PreflightPreview(printer: .busy, layout: .large) }
#endif
