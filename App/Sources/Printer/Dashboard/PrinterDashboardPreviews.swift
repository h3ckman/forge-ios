// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import ForgeUI
import PrinterKit
import SwiftUI
import UIKit

// The rebuilt Printer tab at every layout class (D-25), at an accessibility size, and in its
// states: the demo mode's simulated printer printing, a printer that can't be reached, and
// export only. Nothing leaves the preview but the unreachable printer's failed lookup.

private enum DashboardPreviewPrinter {
    case printing, unreachable, exportOnly

    @MainActor var library: PrinterLibrary {
        switch self {
        case .printing:
            let record = PrinterRecord(name: "Workshop", connection: .init(connector: .demo, address: ""),
                                       machine: MachineDefinition(model: "Ender-3 Pro"))
            return PrinterLibrary(records: [record, Self.spare], selectedID: record.id)
        case .unreachable:
            let record = PrinterRecord(name: "Garage", connection: .init(connector: .moonraker, address: "garage.invalid"))
            return PrinterLibrary(records: [record], selectedID: record.id)
        case .exportOnly:
            return PrinterLibrary(records: [])
        }
    }

    static let spare = PrinterRecord(name: "Studio MK4", connection: .init(connector: .octoPrint, address: "octopi.local"),
                                     look: PrinterRecord.Look(color: "teal", symbol: "cube.fill", hero: "color"))
}

private struct DashboardPreview: View {
    let printer: DashboardPreviewPrinter
    let layout: WorkspaceLayout
    @State private var store = PrinterStore()
    @State private var library: PrinterLibrary

    init(_ printer: DashboardPreviewPrinter, _ layout: WorkspaceLayout) {
        self.printer = printer
        self.layout = layout
        _library = State(initialValue: printer.library)
    }

    var body: some View {
        NavigationStack {
            PrinterDashboardView(library: library)
        }
        .environment(store)
        .environment(\.workspaceLayout, layout)
        .environment(\.horizontalSizeClass, layout == .compact ? .compact : .regular)
    }
}

#Preview("Printing · compact") { DashboardPreview(.printing, .compact) }
#Preview("Printing · medium") { DashboardPreview(.printing, .medium) }
#Preview("Printing · expanded") { DashboardPreview(.printing, .expanded) }
#Preview("Printing · large") { DashboardPreview(.printing, .large) }
#Preview("Printing · compact height") {
    DashboardPreview(.printing, .compact).environment(\.verticalSizeClass, .compact)
}
#Preview("Printing · compact · AX5") { DashboardPreview(.printing, .compact).dynamicTypeSize(.accessibility5) }
#Preview("Printing · large · AX5") { DashboardPreview(.printing, .large).dynamicTypeSize(.accessibility5) }
#Preview("Can't connect · compact") { DashboardPreview(.unreachable, .compact) }
#Preview("Can't connect · expanded") { DashboardPreview(.unreachable, .expanded) }
#Preview("Export only · compact") { DashboardPreview(.exportOnly, .compact) }
#Preview("Export only · expanded") { DashboardPreview(.exportOnly, .expanded) }
#Preview("Export only · compact · AX5") { DashboardPreview(.exportOnly, .compact).dynamicTypeSize(.accessibility5) }

// MARK: - The camera

/// A printing printer with a camera, whose still is a picture drawn for the preview.
private actor PreviewCameraPrinter: PrinterConnection, JobControlling, Webcams {
    let identity = PrinterIdentity(connector: ConnectorID("preview-camera"), printerModel: "Ender-3 Pro")
    let capabilities: Set<PrinterCapability> = [.jobControlling, .webcams]
    private(set) var connectionState: ConnectionState = .disconnected
    let currentSnapshot = PrinterSnapshot.previewPrinting(chamber: false)
    let still: URL

    init(still: URL) { self.still = still }

    func connect() async throws { connectionState = .connected }
    func disconnect() async { connectionState = .disconnected }
    func snapshots() async -> AsyncStream<PrinterSnapshot> { .just(currentSnapshot) }
    func events() async -> AsyncStream<PrinterEvent> { AsyncStream { _ in } }
    func startPrint(_ path: String) async throws {}
    func pausePrint() async throws {}
    func resumePrint() async throws {}
    func cancelPrint() async throws {}
    func webcams() async throws -> [Webcam] {
        [Webcam(name: "Bed", snapshotURL: still), Webcam(name: "Nozzle", snapshotURL: still, rotation: 180)]
    }

    /// A still drawn once into the temporary folder.
    @MainActor static func stillURL() -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "preview-printer-camera.jpg")
        let renderer = ImageRenderer(content: LinearGradient(colors: HeatScale.colors, startPoint: .top, endPoint: .bottom)
            .overlay { Image(systemName: "printer.fill").font(.largeTitle).foregroundStyle(.white) }
            .frame(width: 640, height: 360))
        try? renderer.uiImage?.jpegData(compressionQuality: 0.8)?.write(to: url)
        return url
    }
}

private struct CameraPreview: View {
    let live: Bool
    @State private var store = PrinterStore()
    @Namespace private var zoom

    var body: some View {
        let still = PreviewCameraPrinter.stillURL()
        let cameras = PrinterCamera.all(in: [Webcam(name: "Bed", snapshotURL: still),
                                             Webcam(name: "Nozzle", snapshotURL: still, rotation: 180)])
        Group {
            if live {
                PrinterCameraLiveView(store: store, cameras: cameras, startingAt: cameras[0], printerName: "Workshop")
            } else {
                PrinterCameraCardView(camera: cameras[0], zoom: zoom) { _ in }.padding()
            }
        }
        .task { store.attach(PreviewCameraPrinter(still: still), address: "workshop.local") }
    }
}

#Preview("Camera tile") { CameraPreview(live: false) }
#Preview("Camera tile · AX5") { CameraPreview(live: false).dynamicTypeSize(.accessibility5) }
#Preview("Live view") { CameraPreview(live: true) }
#Preview("Live view · AX5") { CameraPreview(live: true).dynamicTypeSize(.accessibility5) }

// MARK: - The temperature sheet and the accessory

#Preview("Temperature sheet") {
    @Previewable @State var shown = true
    Color.clear.sheet(isPresented: $shown) {
        TemperatureSheetView(heater: Heater(id: "extruder", role: .nozzle(0), name: "extruder", actual: 209.6, target: 210),
                             title: "Hotend", units: DisplayUnits()) { _ in }
    }
}

#Preview("Temperature sheet · °F · AX5") {
    @Previewable @State var shown = true
    Color.clear.sheet(isPresented: $shown) {
        TemperatureSheetView(heater: Heater(id: "bed", role: .bed, name: "heater_bed", actual: 60, target: 60),
                             title: "Bed", units: DisplayUnits(temperature: .fahrenheit)) { _ in }
    }
    .dynamicTypeSize(.accessibility5)
}

private struct AccessoryPreview: View {
    @State private var store = PrinterStore()

    var body: some View {
        TabView {
            Tab("Library", systemImage: "books.vertical") { Color.clear }
            Tab("Printer", systemImage: "printer") { Color.clear }
        }
        .tabViewBottomAccessory {
            PrintStatusAccessoryView(store: store, record: DashboardPreviewPrinter.spare) {}
        }
        .task { store.attach(PreviewFullPrinter(), address: "workshop.local") }
    }
}

#Preview("Print accessory") { AccessoryPreview() }

#Preview("Sidebar rows") {
    @Previewable @State var store = PrinterStore()
    List {
        SidebarPrinterRowView(record: DashboardPreviewPrinter.spare, store: store, isSelected: true)
        SidebarPrinterRowView(record: PrinterRecord(name: "Workshop", connection: .init(connector: .demo, address: "")),
                              store: store, isSelected: false)
    }
    .task { store.attach(PreviewFullPrinter(), address: "workshop.local") }
}
#endif
