// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import ForgeUI
import PrinterKit
import SwiftUI
import UIKit

// Before Printing at every layout class (D-25) and an accessibility size, in its states: an
// idle printer with a bed camera, where only the person's checks are left; a printer busy with
// another print, where the start is blocked; and as the sheet the Printer tab presents. Nothing
// leaves the preview: the camera's still is drawn into the temporary folder.

/// An idle, cold printer with a bed camera whose still is a picture drawn for the preview.
private actor PreflightPreviewPrinter: PrinterConnection, FileUploading, JobControlling, Webcams {
    let identity = PrinterIdentity(connector: ConnectorID("preview-preflight"), printerModel: "Ender-3 Pro")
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
    let still: URL

    init(still: URL) { self.still = still }

    func connect() async throws { connectionState = .connected }
    func disconnect() async { connectionState = .disconnected }
    func snapshots() async -> AsyncStream<PrinterSnapshot> { .just(currentSnapshot) }
    func events() async -> AsyncStream<PrinterEvent> { AsyncStream { _ in } }
    func files() async throws -> [RemoteFile] { [] }
    func upload(_ data: Data, filename: String, options: UploadOptions) async throws -> UploadResult {
        UploadResult(file: RemoteFile(path: filename))
    }
    func deleteFile(_ path: String) async throws {}
    func startPrint(_ path: String) async throws {}
    func pausePrint() async throws {}
    func resumePrint() async throws {}
    func cancelPrint() async throws {}
    func webcams() async throws -> [Webcam] { [Webcam(name: "Bed", snapshotURL: still)] }

    /// A still drawn once into the temporary folder.
    @MainActor static func stillURL() -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "preview-preflight-bed.jpg")
        let renderer = ImageRenderer(content: LinearGradient(colors: HeatScale.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay { Image(systemName: "square.grid.3x3").font(.largeTitle).foregroundStyle(.white) }
            .frame(width: 640, height: 360))
        try? renderer.uiImage?.jpegData(compressionQuality: 0.8)?.write(to: url)
        return url
    }
}

private struct PreflightPreview: View {
    enum Printer { case ready, busy }
    let printer: Printer
    let layout: WorkspaceLayout
    var madeFor: String? = "Creality Ender-3 Pro 0.4 nozzle"
    var isSheet = false
    @State private var store = PrinterStore()

    var body: some View {
        Group {
            if isSheet {
                Color.clear.sheet(isPresented: .constant(true)) { preflight }
            } else {
                NavigationStack { preflight }
            }
        }
        .environment(\.workspaceLayout, layout)
        .environment(\.horizontalSizeClass, layout == .compact ? .compact : .regular)
        .task {
            switch printer {
            case .ready: store.attach(PreflightPreviewPrinter(still: PreflightPreviewPrinter.stillURL()), address: "forge-pi.local")
            case .busy: store.attach(PreviewFullPrinter(), address: "forge-pi.local")
            }
        }
    }

    private var preflight: some View {
        PreflightView(store: store, record: .previewEnder, filename: "benchy_0.4n_PETG.gcode", data: Data(),
                      requirements: PrintRequirements(nozzleDiameter: printer == .ready ? 0.4 : 0.6, material: "PETG",
                                                      bedWidth: 235, bedDepth: 235),
                      madeFor: madeFor,
                      isSheet: isSheet)
    }
}

#Preview("Ready · compact") { PreflightPreview(printer: .ready, layout: .compact) }
#Preview("Ready · medium") { PreflightPreview(printer: .ready, layout: .medium) }
#Preview("Ready · expanded") { PreflightPreview(printer: .ready, layout: .expanded) }
#Preview("Ready · large") { PreflightPreview(printer: .ready, layout: .large) }
#Preview("Ready · compact height") {
    PreflightPreview(printer: .ready, layout: .compact).environment(\.verticalSizeClass, .compact)
}
#Preview("Ready · compact · AX5") { PreflightPreview(printer: .ready, layout: .compact).dynamicTypeSize(.accessibility5) }
#Preview("Unknown printer · compact") { PreflightPreview(printer: .ready, layout: .compact, madeFor: nil) }
#Preview("Blocked · compact") { PreflightPreview(printer: .busy, layout: .compact) }
#Preview("Blocked · expanded") { PreflightPreview(printer: .busy, layout: .expanded) }
#Preview("Sheet · compact") { PreflightPreview(printer: .ready, layout: .compact, isSheet: true) }
#endif
