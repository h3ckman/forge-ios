// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI
import TipKit

/// The Printer tab: the chosen printer under its own hero, its live status, temperatures and
/// camera, after the Gallery's Printer Dashboard scene. The title menu switches printers; with
/// none, the tab is export only (D-36). Every part appears only when the connection has the
/// capability behind it (forge D-39).
struct PrinterDashboardView: View {
    let library: PrinterLibrary
    @Environment(PrinterStore.self) private var store
    @Environment(\.displayUnits) private var units
    @Environment(\.forgeMotion) private var motion
    @Environment(\.openHelp) private var openHelp
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.printerClockNow) private var fixedNow
    @Environment(\.timeZone) private var timeZone
    @State private var sending = GCodeSending()
    /// What the file picker picks, kept apart from `isPicking`: SwiftUI sets that to false
    /// before it calls the completion (forge-ios#176).
    @State private var picksFolder = false
    @State private var isPicking = false
    @State private var preflighting = false
    @State private var editing: Heater?
    @State private var liveCamera: PrinterCamera?
    /// Whether the page's status line has scrolled under the bar, which then shows it as its subtitle.
    @State private var statusInBar = false
    @State private var confirmingEmergencyStop = false
    @State private var photo: Image?
    @Namespace private var zoom
    private let tourTip = TourPrinterTip()

    var body: some View {
        let record = library.selected
        Group {
            if let record, !store.isExportOnly {
                page(record)
            } else {
                PrinterExportOnlyView(store: store, sending: sending, chooseFile: { pick(folder: false) },
                                      chooseFolder: { pick(folder: true) })
                    .navigationTitle("Printer")
            }
        }
        .toolbarTitleMenu { if !library.records.isEmpty { printerPicker } }
        .printerDestinations(store: store, library: library)
        // Here, not on a card: the connection must not depend on which card shows. A new
        // address or API key changes the target, so it reconnects.
        .task(id: PrinterStore.Target(record)) { store.connect(to: record) }
        .onChange(of: store.identity) { _, identity in
            guard let identity, let id = record?.id, store.currentTarget?.id == id else { return }
            library.propose(from: identity, for: id)
        }
        .fileImporter(isPresented: $isPicking,
                      allowedContentTypes: picksFolder ? [.folder] : GCodeSending.gcodeTypes) { result in
            let folder = picksFolder
            guard case .success(let url) = result else { return }
            Task { folder ? await sending.save(to: url) : await sending.stage(url) }
        }
        .sheet(isPresented: $preflighting) {
            if let data = sending.data, let staged = sending.staged {
                PreflightView(store: store, record: record, filename: staged.lastPathComponent, data: data,
                              requirements: sending.requirements, madeFor: sending.madeFor, isSheet: true) { sending.started($0) }
            }
        }
        .sheet(item: $editing) { heater in
            TemperatureSheetView(heater: heater, title: heater.title(among: store.snapshot.heaters), units: units) { celsius in
                Task { await store.setTarget(heater.id, celsius: celsius) }
            }
        }
        .fullScreenCover(item: $liveCamera) { camera in
            PrinterCameraLiveView(store: store, cameras: PrinterCamera.all(in: store.webcams), startingAt: camera,
                                  printerName: record?.name ?? store.printerName)
                .zoomTransition(from: camera.id, in: zoom)
        }
    }

    private func pick(folder: Bool) {
        picksFolder = folder
        isPicking = true
    }

    // MARK: The page

    private func page(_ record: PrinterRecord) -> some View {
        let status = PrinterDashboardStatus(store: store, printerName: record.name, now: fixedNow ?? .now, timeZone: timeZone)
        return ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                IdentityHeroHeader(record.touch, photo: photo) {
                    header(record, status: status)
                }
                VStack(spacing: Tokens.Spacing.l) {
                    TipView(TipsSetting.tour.currentTip as? TourPrinterTip) { _ in
                        tourTip.invalidate(reason: .actionPerformed)
                        openHelp(.printers)
                    }
                    PrinterDashboardColumns {
                        PrinterStatusHeroView(store: store, status: status) { editing = $0 }
                        if typeSize.isAccessibilitySize {
                            PrinterReadingsCardView(store: store) { editing = $0 }
                        }
                        SendGCodeCardView(store: store, sending: sending, chooseFile: { pick(folder: false) },
                                          chooseFolder: { pick(folder: true) }, preflight: { preflighting = true })
                    } trailing: {
                        PrinterTemperaturesCardView(store: store) { editing = $0 }
                        if let camera = PrinterCamera.all(in: store.webcams).first {
                            PrinterCameraCardView(camera: camera, zoom: zoom) { liveCamera = $0 }
                        }
                        PrinterHealthCardView(store: store)
                        LastJobCardView(store: store)
                    }
                }
                .padding(.horizontal, Tokens.Spacing.l)
                .padding(.bottom, Tokens.Spacing.xxxl)
            }
        }
        .ignoresSafeArea(edges: .top)
        // The hero runs under the bar and blurs into it, with no line where the bar ends.
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background(Backdrop.groupedBackground)
        .navigationTitle(record.name)
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .subtitle) {
                Text(status.statusLine)
                    .opacity(statusInBar ? 1 : 0)
                    .accessibilityHidden(!statusInBar)
            }
            if store.can(.emergencyStopping) {
                ToolbarItem(placement: .topBarLeading) { emergencyStop }
            }
        }
        .task(id: record.id) { photo = Self.photo(for: record) }
        .sensoryFeedback(.selection, trigger: record.id)
    }

    /// The name, the live status under it on the page's own ground (UI-9), and what the printer
    /// is. The bar sits over the hero, where a subtitle can't be read, so it takes the status only
    /// once this line has scrolled under it.
    private func header(_ record: PrinterRecord, status: PrinterDashboardStatus) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            Text(record.name)
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            Text(status.statusLine)
                .font(.headline)
                .contentTransition(.numericText())
                .onGeometryChange(for: Bool.self) { proxy in
                    proxy.frame(in: .scrollView(axis: .vertical)).maxY < Tokens.Size.hitTarget * 2
                } action: { under in
                    withAnimation(motion.resolve(.forge())) { statusInBar = under }
                }
                .accessibilityIdentifier("printer.status")
            if let details = details(record) {
                Text(details)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// "Ender-3 Pro · Klipper (Moonraker) · forge-pi.local": the model, how it's connected, where.
    private func details(_ record: PrinterRecord) -> String? {
        let address = PrinterConnectors.displayAddress(record.connection.address)
        let parts = [record.machine.model ?? store.identity?.printerModel,
                     PrinterConnectors.title(record.connection.connector),
                     address.isEmpty ? nil : address].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private static func photo(for record: PrinterRecord) -> Image? {
        guard case .photo = record.touch.hero else { return nil }
        return PrinterPhotos.image(for: record.id).map(Image.init(uiImage:))
    }

    // MARK: Toolbar

    /// The saved printers, and export only. Each says its state when it's the one connected.
    private var printerPicker: some View {
        Picker("Printer", selection: Binding(get: { library.selected?.id }, set: { library.select($0) })) {
            ForEach(library.records) { record in
                Label {
                    Text(record.name)
                    if record.id == library.selected?.id {
                        Text(PrinterDashboardStatus(store: store, printerName: record.name).statusLine)
                    }
                } icon: {
                    Image(systemName: record.touch.symbol)
                }
                .tag(Optional(record.id))
            }
            Label("No Printer (Export Only)", systemImage: "square.and.arrow.up").tag(UUID?.none)
        }
        .accessibilityIdentifier("printer.menu")
    }

    /// Only where the stop is immediate (EmergencyStopping); never a queued M112.
    private var emergencyStop: some View {
        Button("Emergency Stop", systemImage: "exclamationmark.octagon.fill", role: .destructive) {
            confirmingEmergencyStop = true
        }
        .disabled(store.link != .connected)
        // Asks first, anchored to the button (UI-21): the same for a tap, VoiceOver and Switch Control.
        .confirmationDialog("Stop the printer now?", isPresented: $confirmingEmergencyStop, titleVisibility: .visible) {
            Button("Emergency Stop", role: .destructive) { Task { await store.emergencyStop() } }
        } message: {
            Text("Heaters and motors stop at once, and the printer needs a restart before it prints again.")
        }
        .accessibilityIdentifier("printer.emergency-stop")
    }
}
