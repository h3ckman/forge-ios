// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI
import Testing
import UIKit
@testable import Forge
@testable import LiveActivityShared

/// The rebuilt Printer tab and the print outside the app, one picture per core view for the
/// overhaul's Phase 1 review (`docs/ui/screens.md`; forge#212): the dashboard while printing
/// (iPhone, accessibility text, iPad) and with no printer, the temperature sheet, Printers, Add
/// Printer, a printer's settings, the preflight, Printer Health, the Live Activity and Siri's
/// status card. The sample data is each screen's preview's. References are
/// `Snapshots/overhaul-printer-*.png`.
@Suite("Overhaul printer snapshots", .serialized) @MainActor
struct OverhaulPrinterSnapshotTests {
    private static let workshop = PrinterRecord(
        name: "Workshop", connection: .init(connector: .demo, address: ""),
        machine: MachineDefinition(model: "Ender-3 Pro"))
    private static let studio = PrinterRecord(
        name: "Studio MK4", connection: .init(connector: .octoPrint, address: "octopi.local"),
        look: PrinterRecord.Look(color: "teal", symbol: "cube.fill", hero: "color"))
    private static let garage = PrinterRecord(
        name: "Garage", connection: .init(connector: .moonraker, address: "http://192.0.2.10:7125"),
        machine: MachineDefinition(model: "Ender-3 Pro", buildVolume: BuildVolume(x: 235, y: 235, z: 250), gcodeFlavor: "klipper"),
        hardware: HardwareSnapshot(nozzleDiameter: 0.4, nozzleMaterial: "Brass", loadedMaterial: "PLA", buildPlate: "Textured PEI"))

    /// The time "Done about" counts from, fixed so the pictures don't change with the hour.
    nonisolated static let now = Date(timeIntervalSince1970: 1_796_982_000)

    private func snapshot(_ view: some View, _ layout: Snapshot.Layout, _ name: String) async throws {
        let view = view.environment(\.printerClockNow, Self.now).environment(\.printActivityNow, Self.now)
            .environment(\.timeZone, TimeZone(identifier: "UTC")!)
        let image = try await AppSnapshot.render(view, in: layout)
        try AppSnapshot.assert(image, named: "overhaul-printer-\(name)-\(layout.name)")
    }

    /// A store already connected to `record` (the demo mode's simulated printer, or export only
    /// with none), so the dashboard's own `connect(to:)` finds it in place.
    private func connected(to record: PrinterRecord?) async throws -> PrinterStore {
        let store = PrinterStore()
        store.clock = { Self.now }
        if let record, record.connection.connector == .demo {
            // On the fixed clock, so its progress, temperatures and history don't move between runs.
            store.attach(DemoPrinter(clock: { Self.now }), address: "", as: record)
        } else {
            store.connect(to: record)
        }
        for _ in 0..<100 where store.link != .connected || (record != nil && store.snapshot.job == nil) {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(store.link == .connected)
        return store
    }

    // MARK: The dashboard

    @Test("The dashboard while printing", arguments: [Snapshot.Layout.compact, .compactAX, .expanded])
    func dashboardPrinting(_ layout: Snapshot.Layout) async throws {
        let library = PrinterLibrary(records: [Self.workshop, Self.studio], selectedID: Self.workshop.id)
        let store = try await connected(to: Self.workshop)
        let view = NavigationStack { PrinterDashboardView(library: library) }.environment(store)
        try await snapshot(view, layout, "dashboard-printing")
    }

    @Test("The dashboard with no printer")
    func dashboardNoPrinter() async throws {
        let store = try await connected(to: nil)
        #expect(store.isExportOnly)
        let view = NavigationStack { PrinterDashboardView(library: PrinterLibrary(records: [])) }.environment(store)
        try await snapshot(view, .compact, "dashboard-none")
    }

    @Test("The temperature sheet")
    func temperatureSheet() async throws {
        let heater = Heater(id: "extruder", role: .nozzle(0), name: "extruder", actual: 209.6, target: 210)
        let view = Color.clear.sheet(isPresented: .constant(true)) {
            TemperatureSheetView(heater: heater, title: "Hotend", units: DisplayUnits()) { _ in }
        }
        try await snapshot(view, .compact, "temperature-sheet")
    }

    // MARK: Setup

    @Test("Printers, with two printers")
    func printers() async throws {
        let library = PrinterLibrary(records: [Self.garage, Self.studio], selectedID: Self.garage.id)
        let view = NavigationStack { PrintersView(library: library, discovery: FoundNetwork()) }.environment(PrinterStore())
        try await snapshot(view, .compact, "printers")
    }

    @Test("Add Printer with printers found")
    func addPrinter() async throws {
        let view = AddPrinterSheetView(library: PrinterLibrary(records: [Self.garage]), discovery: FoundNetwork(), patience: .zero)
            .environment(PrinterStore())
        try await snapshot(view, .compact, "add-printer")
    }

    @Test("A printer's settings")
    func printerSettings() async throws {
        let view = PrinterSettingsSheetView(library: PrinterLibrary(records: [Self.garage]), record: Self.garage)
            .environment(PrinterStore())
        try await snapshot(view, .compact, "printer-settings")
    }

    // MARK: Printing and the doctor

    @Test("The preflight, ready", arguments: [Snapshot.Layout.compact, .compactAX])
    func preflightReady(_ layout: Snapshot.Layout) async throws {
        let store = PrinterStore()
        store.attach(IdlePrinterWithCamera(still: IdlePrinterWithCamera.stillURL()), address: "forge-pi.local")
        for _ in 0..<100 where store.link != .connected || store.webcams.isEmpty {
            try await Task.sleep(for: .milliseconds(20))
        }
        let requirements = PrintRequirements(nozzleDiameter: 0.4, material: "PETG", bedWidth: 235, bedDepth: 235)
        let view = NavigationStack {
            PreflightView(store: store, record: Self.garage, filename: "benchy_0.4n_PETG.gcode", data: Data(),
                          requirements: requirements, madeFor: "Creality Ender-3 Pro 0.4 nozzle")
        }
        try await snapshot(view, layout, "preflight-ready")
    }

    @Test("Printer Health with findings")
    func health() async throws {
        let store = await PrinterStore.doctorPreview(now: { Self.now })
        #expect(store.doctor.diagnosis?.findings.isEmpty == false)
        let view = NavigationStack { PrinterHealthPageView() }.environment(store)
        try await snapshot(view, .compact, "health")
    }

    // MARK: Outside the app

    private static let activity = PrintActivityAttributes(
        info: PrintActivityInfo(printerName: "Ender 3 Pro", file: "gears/planetary-carrier_0.2mm_PLA.gcode"),
        look: PrintActivityLook(color: "teal", symbol: "cube.fill"))

    private static var printingState: PrintActivityState {
        PrintActivityState(phase: .printing, progress: 0.42, layer: 57, layerCount: 140,
                           endsAt: Self.now.addingTimeInterval(5_400).timeIntervalSince1970,
                           nozzle: .init(actual: 214.6, target: 215), bed: .init(actual: 60.1, target: 60))
    }

    @Test("The Live Activity's Lock Screen while printing, Dark")
    func lockScreen() async throws {
        let view = SystemStage(alignment: .top) {
            PrintActivityLockScreenView(attributes: Self.activity, state: Self.printingState)
                .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.xl))
        }
        try await snapshot(view, .compactDark, "lock-screen")
    }

    @Test("The Dynamic Island, expanded, Dark")
    func islandExpanded() async throws {
        let view = SystemStage(alignment: .top) {
            ExpandedIslandStage(attributes: Self.activity, state: Self.printingState)
        }
        try await snapshot(view, .compactDark, "island-expanded")
    }

    @Test("The Siri status snippet")
    func siriStatus() async throws {
        let status = PrintStatus(link: .connected, snapshot: .previewPrinting(chamber: false), lastError: nil,
                                 printerName: "Workshop", touch: Self.studio.touch, units: DisplayUnits(),
                                 now: Date(timeIntervalSince1970: 1_796_982_000))
        let view = SystemStage(alignment: .bottom) {
            PrinterSnippetView(content: .status(status))
                .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.xl))
        }
        try await snapshot(view, .compact, "siri-status")
    }
}

/// A network that answers at once with four printers, one of them a kind Thingforge can't talk to.
private struct FoundNetwork: PrinterDiscovery {
    func printers() -> AsyncStream<[DiscoveredPrinter]> { AsyncStream { _ in } }
    func updates() -> AsyncStream<DiscoveryUpdate> {
        AsyncStream {
            $0.yield(DiscoveryUpdate(printers: DiscoveredPrinter.merge([
                ServiceAnnouncement(name: "Moonraker @ workshop", service: .moonraker, host: "192.0.2.10", port: 7125),
                ServiceAnnouncement(name: "Moonraker @ garage-pi", service: .moonraker, host: "192.0.2.20", port: 7125),
                ServiceAnnouncement(name: "OctoPrint instance on octopi-2", service: .octoPrint, host: "192.0.2.11", port: 80,
                                    txt: ["path": "/"]),
                ServiceAnnouncement(name: "PrusaLink at mini", service: .prusaLink, host: "192.0.2.12", port: 80),
            ]), access: .allowed))
        }
    }
}

/// An idle, cold printer with a bed camera whose still is drawn into the temporary folder, so
/// nothing loads over the network.
private actor IdlePrinterWithCamera: PrinterConnection, FileUploading, JobControlling, Webcams {
    let identity = PrinterIdentity(connector: ConnectorID("test-preflight"), printerModel: "Ender-3 Pro")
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

    @MainActor static func stillURL() -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "overhaul-preflight-bed.jpg")
        let renderer = ImageRenderer(content: LinearGradient(colors: HeatScale.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay { Image(systemName: "square.grid.3x3").font(.largeTitle).foregroundStyle(.white) }
            .frame(width: 640, height: 360))
        try? renderer.uiImage?.jpegData(compressionQuality: 0.8)?.write(to: url)
        return url
    }
}

/// What the system draws around a Live Activity or a Siri card: a plain gray backdrop, so the
/// black island shows in Dark, and the card inset by the Lock Screen's margins.
private struct SystemStage<Content: View>: View {
    let alignment: Alignment
    @ViewBuilder let content: Content

    var body: some View {
        ZStack(alignment: alignment) {
            Color(.secondarySystemBackground).ignoresSafeArea()
            content
                .padding(.horizontal, Tokens.Spacing.m)
                .padding(.vertical, Tokens.Spacing.xxxl)
        }
    }
}

/// The expanded Dynamic Island's regions as `PrintActivityWidget.kitIsland` lays them out, from
/// the same pieces: WidgetKit draws the island itself only on a device, so this stands in for it
/// on a black capsule the island's width.
private struct ExpandedIslandStage: View {
    let attributes: PrintActivityAttributes
    let state: PrintActivityState

    var body: some View {
        let look = attributes.look
        VStack(spacing: Tokens.Spacing.s) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    PrintPhaseBadgeView(phase: state.phase)
                    PercentText(progress: PrintActivityStyle.fraction(state))
                        .font(.title2.weight(.semibold))
                }
                Spacer(minLength: Tokens.Spacing.s)
                Text(attributes.info.shortFile)
                    .font(.headline)
                    .lineLimit(1)
                Spacer(minLength: Tokens.Spacing.s)
                VStack(alignment: .trailing, spacing: Tokens.Spacing.xs) {
                    HStack(spacing: Tokens.Spacing.xs) {
                        if let identity = look?.identityColor { IdentityDot(identity) }
                        Text(attributes.info.printerName).lineLimit(1)
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    TimeLeftText(state: state)
                        .font(.title2.weight(.semibold))
                }
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                ProgressView(value: PrintActivityStyle.fraction(state))
                    .tint(PrintActivityStyle.color(state.phase))
                HStack {
                    LayerText(state: state)
                    Spacer(minLength: Tokens.Spacing.s)
                    PrintActivityHeatersView(state: state)
                }
                .monospacedDigit()
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
        }
        .padding(Tokens.Spacing.l)
        .background(.black, in: .rect(cornerRadius: 44))
        .environment(\.colorScheme, .dark)
    }
}
