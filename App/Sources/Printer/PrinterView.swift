// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import TipKit
import UniformTypeIdentifiers
import ForgeUI
import GCodeKit
import PrinterKit

/// The Printer tab (forge-ios#4, #9). The layout follows the printer's state rather than a
/// card wall: what matters now comes first (forge docs/research/ux-landscape.md › Printer
/// tab). Each section appears only when the connection has the capability behind it
/// (forge D-39), down to export only, which works with no printer set up at all.
struct PrinterView: View {
    var library: PrinterLibrary = .shared
    @Environment(PrinterStore.self) private var store

    var body: some View {
        // No saved printer means export only: G-code can still go to Files, an SD card, or
        // the share sheet (D-36).
        let selected = library.selected
        PrinterDashboard(store: store, record: selected)
            // Here, not on the dashboard: the connection must not depend on which card shows.
            // A new address or API key changes the target, so it reconnects.
            .task(id: PrinterStore.Target(selected)) { store.connect(to: selected) }
            .onChange(of: store.identity) { _, identity in
                guard let identity, let id = selected?.id, store.currentTarget?.id == id else { return }
                library.propose(from: identity, for: id)
            }
            .toolbarTitleMenu {
                if !library.records.isEmpty {
                    Picker("Printer", selection: Binding(get: { library.selected?.id }, set: { library.select($0) })) {
                        ForEach(library.records) { Text($0.name).tag(Optional($0.id)) }
                        Text("No printer (export only)").tag(UUID?.none)
                    }
                }
            }
    }
}

struct PrinterDashboard: View {
    let store: PrinterStore
    var record: PrinterRecord? = nil
    @Environment(\.workspaceLayout) private var layout
    @Environment(\.openHelp) private var openHelp
    private let tourTip = TourPrinterTip()
    @State private var editing: Heater?
    @State private var confirmingCancel = false
    @State private var confirmingEmergencyStop = false

    var body: some View {
        if store.isExportOnly {
            SendGCodeCard(store: store, record: record, exportOnly: true)
                .background(Tokens.Color.background)
        } else {
            dashboard
        }
    }

    private var dashboard: some View {
        ScrollView {
            VStack(spacing: Tokens.Spacing.m) {
                TipView(tourTip) { _ in
                    tourTip.invalidate(reason: .actionPerformed)
                    openHelp(.printers)
                }
                if layout == .compact {
                    VStack(spacing: Tokens.Spacing.m) { status; job; jobSummary; health; temperatures; controls; send }
                } else {
                    HStack(alignment: .top, spacing: Tokens.Spacing.l) {
                        VStack(spacing: Tokens.Spacing.m) { status; job; jobSummary; send }
                        VStack(spacing: Tokens.Spacing.m) { health; temperatures; controls }
                    }
                }
            }
            .padding(Tokens.Spacing.l)
        }
        .background(Tokens.Color.background)
        .toolbar {
            // Only where the stop is immediate (EmergencyStopping); never a queued M112.
            if store.can(.emergencyStopping) {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Emergency stop", systemImage: "exclamationmark.octagon.fill", role: .destructive) {
                        confirmingEmergencyStop = true
                    }
                    .disabled(store.link != .connected)
                    // Asks first, anchored to the button (UI-21): the same for a tap, VoiceOver and Switch Control.
                    .confirmationDialog("Stop the printer now?", isPresented: $confirmingEmergencyStop,
                                        titleVisibility: .visible) {
                        Button("Emergency stop", role: .destructive) {
                            Task { await store.emergencyStop() }
                        }
                    } message: {
                        Text("Heaters and motors stop at once, and the printer needs a restart before it prints again.")
                    }
                }
            }
        }
        .sheet(item: $editing) { heater in
            TemperatureSheet(heater: heater, title: heaterTitle(heater)) { value in
                Task { await store.setTarget(heater.id, celsius: value) }
            }
            .presentationDetents([.medium])
        }
        .confirmationDialog("Cancel this print?", isPresented: $confirmingCancel, titleVisibility: .visible) {
            Button("Cancel print", role: .destructive) { Task { await store.cancel() } }
            Button("Keep printing", role: .cancel) {}
        } message: {
            Text("\(store.snapshot.job?.file ?? "The current file") at \(percent(store.progress)). This can't be undone.")
        }
    }

    // MARK: Cards

    private var status: some View {
        Card {
            HStack {
                Circle().fill(stateColor).frame(width: Tokens.Size.statusDot, height: Tokens.Size.statusDot)
                Text(stateTitle).font(.headline)
                Spacer()
                Text(linkText).font(.caption).foregroundStyle(.secondary)
            }
            if case .failed = store.link {
                Button("Try again", systemImage: "arrow.clockwise") { store.retry() }
                    .actionButton(.secondary)
            }
            if let message = firmwareMessage {
                Text(message).font(.callout).foregroundStyle(.secondary)
            }
            if let action = store.recoveryAction {
                Button(recoveryTitle(action)) { Task { await store.recover(action) } }
                    .actionButton(.secondary)
            }
            if let error = store.lastError {
                Label(error, systemImage: "exclamationmark.triangle").font(.callout).foregroundStyle(Tokens.Color.Status.warning)
            }
        }
    }

    @ViewBuilder private var job: some View {
        if let job = store.snapshot.job {
            if store.hasJob || job.state == .complete {
                Card {
                    Text(job.file ?? "Untitled").font(.headline).lineLimit(2)
                    let shown = store.progress ?? (job.state == .complete ? 1 : 0)
                    ProgressView(value: shown)
                    HStack {
                        Text(percent(shown)).monospacedDigit()
                        Spacer()
                        if let left = store.timeLeft {
                            VStack(alignment: .trailing) {
                                Text("\(Duration.seconds(left).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))) left")
                                let done = Date.now.addingTimeInterval(left).formatted(date: .omitted, time: .shortened)
                                Text(store.isTimeLeftEstimated ? "done ~\(done) · from file progress" : "done ~\(done) · printer's estimate")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    if let layer = job.layer, let total = job.layerCount {
                        Text("Layer \(layer) of \(total)").font(.callout).foregroundStyle(.secondary)
                    }
                }
            } else if store.link == .connected, store.snapshot.firmware.isReady {
                Card {
                    Text("Ready").font(.headline)
                    Text("Send G-code below: upload it, or upload and print after the preflight.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder private var temperatures: some View {
        let heaters = store.snapshot.heaters
        if !heaters.isEmpty {
            Card {
                Text("Temperatures").font(.headline)
                ForEach(Array(heaters.enumerated()), id: \.element.id) { index, heater in
                    if index > 0 { Divider() }
                    heaterRow(heater)
                }
            }
        }
    }

    @ViewBuilder private var controls: some View {
        if store.hasJob, store.can(.jobControlling) {
            Card {
                HStack {
                    if store.isPaused {
                        Button("Resume", systemImage: "play.fill") { Task { await store.resume() } }
                            .actionButton(.primary)
                    } else {
                        Button("Pause", systemImage: "pause.fill") { Task { await store.pause() } }
                            .actionButton(.secondary)
                    }
                    Spacer()
                    Button("Cancel", systemImage: "xmark", role: .destructive) { confirmingCancel = true }
                        .actionButton(.secondary)
                }
            }
        }
    }

    private var send: some View {
        SendGCodeCard(store: store, record: record)
    }

    private var jobSummary: some View { JobSummaryCard(store: store) }

    private var health: some View { PrinterHealthCard(store: store) }

    private func heaterRow(_ heater: Heater) -> some View {
        let editable = store.can(.temperatureControlling)
        return Button { editing = heater } label: {
            HStack {
                Text(heaterTitle(heater))
                Spacer()
                Text(celsius(heater.actual)).monospacedDigit()
                Text("/ \(heater.target.map { $0 > 0 ? celsius($0) : "off" } ?? "–")")
                    .foregroundStyle(.secondary).monospacedDigit()
                if editable {
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(store.link != .connected || !editable)
        .accessibilityHint(editable ? "Set the \(heaterTitle(heater).lowercased()) temperature" : "")
    }

    private func heaterTitle(_ heater: Heater) -> String {
        let nozzles = store.snapshot.heaters.filter { if case .nozzle = $0.role { true } else { false } }.count
        switch heater.role {
        case .nozzle(let n): return nozzles > 1 ? "Hotend \(n + 1)" : "Hotend"
        case .bed: return "Bed"
        case .chamber: return "Chamber"
        case .other(let name): return name.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    // MARK: Text

    private var stateTitle: String {
        if store.isExportOnly { return "Export only" }
        switch store.snapshot.firmware {
        case .halted: return "Halted"
        case .starting: return "Starting up"
        case .disconnected: return "Firmware offline"
        case .ready, .unknown: break
        }
        switch store.snapshot.job?.state {
        case .printing: return "Printing"
        case .paused: return "Paused"
        case .complete: return "Finished"
        case .cancelled: return "Cancelled"
        case .error: return "Print error"
        default: return store.link == .connected ? "Ready" : "Not connected"
        }
    }

    private var stateColor: AdaptiveColor {
        if store.link != .connected || store.isExportOnly { return Tokens.Color.Printer.offline }
        switch store.snapshot.firmware {
        case .halted: return Tokens.Color.Printer.error
        case .ready, .unknown: break
        default: return Tokens.Color.Status.warning
        }
        switch store.snapshot.job?.state {
        case .printing: return Tokens.Color.Printer.printing
        case .paused: return Tokens.Color.Printer.paused
        case .error: return Tokens.Color.Printer.error
        case .complete: return Tokens.Color.Printer.done
        default: return Tokens.Color.Printer.idle
        }
    }

    private var linkText: String {
        switch store.link {
        case .idle: "Offline"
        case .connecting: "Connecting…"
        case .connected: PrinterConnectors.displayAddress(store.address)
        case .reconnecting(let n): "Reconnecting (\(n))…"
        case .failed: "Can't connect"
        }
    }

    private var firmwareMessage: String? {
        if case .failed(let why) = store.link { return why }
        return store.snapshot.firmware.message
    }

    private func recoveryTitle(_ action: RecoveryAction) -> String {
        switch action {
        case .firmwareRestart: "Restart firmware"
        case .hostRestart: "Restart host"
        }
    }

    private func celsius(_ v: Double?) -> String { v.map { "\(Int($0.rounded()))°" } ?? "–" }
    private func percent(_ v: Double?) -> String { (v ?? 0).formatted(.percent.precision(.fractionLength(0))) }
}

/// Send G-code anywhere: share it (AirDrop, Messages…), save it to Files or an SD card in a
/// USB-C reader (the Export connector, tier 0), or upload it to the connected printer when
/// it takes files. Starting a print goes only through the preflight sheet (D-17). With no
/// printer it is the whole tab: one empty state until a file is chosen.
private struct SendGCodeCard: View {
    let store: PrinterStore
    let record: PrinterRecord?
    var exportOnly = false
    private enum Picking { case gcode, folder }
    /// What the picker picks, kept apart from `isPicking`: SwiftUI sets that to false before
    /// it calls the completion (forge-ios#176).
    @State private var picking = Picking.gcode
    @State private var isPicking = false
    @State private var staged: URL?
    @State private var data: Data?
    @State private var status: String?
    @State private var working = false
    @State private var requirements = PrintRequirements()
    @State private var preflighting = false

    private static let gcodeTypes: [UTType] = ["gcode", "bgcode", "gco"].compactMap { UTType(filenameExtension: $0, conformingTo: .data) }

    var body: some View {
        Group {
            if exportOnly, staged == nil {
                noPrinter
            } else if exportOnly {
                ScrollView { card.padding(Tokens.Spacing.l).frame(maxWidth: 600) }
                    .frame(maxWidth: .infinity)
            } else {
                card
            }
        }
        .disabled(working)
        .sheet(isPresented: $preflighting) {
            if let data, let staged {
                NavigationStack {
                    PreflightSheet(store: store, record: record, filename: staged.lastPathComponent, data: data, requirements: requirements) { result in
                        status = String(localized: "Printing \(result.file.path).")
                    }
                }
            }
        }
        .fileImporter(
            isPresented: $isPicking,
            allowedContentTypes: picking == .folder ? [.folder] : Self.gcodeTypes
        ) { result in
            let mode = picking
            guard case .success(let url) = result else { return }
            Task { mode == .folder ? await save(to: url) : await stage(url) }
        }
    }

    private func pick(_ kind: Picking) {
        picking = kind
        isPicking = true
    }

    private var noPrinter: some View {
        // One prominent action and the others as plain text buttons, so three buttons don't
        // stack in three styles at three widths (forge-ios#179).
        ContentUnavailableView {
            Label("No printer", systemImage: "printer")
        } description: {
            Text("Save G-code to print it from Files or an SD card, or add a printer to watch and start prints here.")
        } actions: {
            Button("Choose G-code…") { pick(.gcode) }
                .actionButton(.primary)
            NavigationLink("Set Up a Printer") { PrinterListView() }
            if let page = HelpPage(.printers) {
                NavigationLink("Learn More") { HelpView(page) }
            }
        }
    }

    private var card: some View {
        Card {
            Text("Send G-code").font(.headline)
            if let staged {
                Label(staged.lastPathComponent, systemImage: "doc").lineLimit(1)
                ViewThatFits(in: .horizontal) {
                    HStack { actions }
                    VStack(alignment: .leading) { actions }
                }
            } else {
                Text(canSendToPrinter
                     ? "Share a G-code file, save it to Files or an SD card, or send it to the printer."
                     : "Share a G-code file, or save it to Files or an SD card in a USB-C reader.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Button(staged == nil ? "Choose G-code…" : "Choose another…", systemImage: "doc.badge.plus") { pick(.gcode) }
                .actionButton(.secondary)
            if let status {
                Text(status).font(.callout).foregroundStyle(.secondary)
            }
            if exportOnly {
                NavigationLink("Set Up a Printer") { PrinterListView() }
            }
        }
    }

    @ViewBuilder private var actions: some View {
        if let staged {
            ShareLink(item: staged) { Label("Share", systemImage: "square.and.arrow.up") }
                .actionButton(.secondary)
        }
        Button("Save to Files or SD card…", systemImage: "sdcard") { pick(.folder) }
            .actionButton(.secondary)
        if canSendToPrinter {
            Button("Send to printer", systemImage: "printer") { Task { await sendToPrinter() } }
                .actionButton(.secondary)
                .disabled(store.link != .connected)
        }
        if canSendToPrinter, store.canUploadAndPrint {
            Button("Upload and print…", systemImage: "play.fill") { preflighting = true }
                .actionButton(.primary)
                .disabled(store.link != .connected)
        }
    }

    private var canSendToPrinter: Bool { store.can(.fileUploading) && !store.isExportOnly }

    /// Copies the picked file into the staging folder, so it can be shared and resent.
    private func stage(_ url: URL) async {
        working = true
        defer { working = false }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let bytes = try Data(contentsOf: url)
            let folder = ExportStaging.folder
            for old in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
                try? FileManager.default.removeItem(at: old)   // our own staging copies only
            }
            let result = try await ExportConnection(folder: folder).upload(bytes, filename: url.lastPathComponent)
            let copy = folder.appendingPathComponent(result.file.path)
            staged = copy
            data = bytes
            requirements = PrintRequirements(gcodeAt: copy)
            status = nil
        } catch {
            status = error.localizedDescription
        }
    }

    /// The Export connector, writing into the picked folder (Files, an SD card).
    private func save(to folder: URL) async {
        guard let data, let staged else { return }
        working = true
        defer { working = false }
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        do {
            let export = ExportConnection(folder: folder)
            try await export.connect()
            let result = try await export.upload(data, filename: staged.lastPathComponent)
            status = "Saved as \(result.file.path) in \(folder.lastPathComponent)."
        } catch {
            status = error.localizedDescription
        }
    }

    private func sendToPrinter() async {
        guard let data, let staged else { return }
        working = true
        defer { working = false }
        if let result = await store.send(data, filename: staged.lastPathComponent) {
            status = "On the printer as \(result.file.path). Start it from the printer, or use Upload and print."
        }
    }
}

/// Set a heater by keypad and presets: no free slider (UX review).
private struct TemperatureSheet: View {
    let heater: Heater
    let title: String
    let apply: (Double) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    /// Presets from Alex's tuned profiles (PLA+ first layer 205/65; PETG 235/80).
    private var presets: [(String, Double)] {
        switch heater.role {
        case .nozzle: [("Off", 0), ("PLA+", 205), ("PETG", 235)]
        case .bed: [("Off", 0), ("PLA+", 65), ("PETG", 80)]
        case .chamber, .other: [("Off", 0)]
        }
    }

    private var maximum: Double {
        switch heater.role {
        case .nozzle: 270
        case .bed: 120
        case .chamber: 70
        case .other: 120
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("°C", text: $text).keyboardType(.numberPad).font(.title2.monospacedDigit())
                } footer: {
                    Text("0 turns it off. Up to \(Int(maximum))°C.")
                }
                Section("Presets") {
                    HStack {
                        ForEach(presets, id: \.0) { name, value in
                            Button("\(name)\(value > 0 ? " \(Int(value))°" : "")") { set(value) }
                                .actionButton(.secondary)
                        }
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Set") { if let v = Double(text) { set(v) } }.disabled(Double(text) == nil)
                }
            }
            .onAppear { text = (heater.target ?? 0) > 0 ? String(Int(heater.target ?? 0)) : "" }
        }
    }

    private func set(_ value: Double) {
        apply(min(max(0, value), maximum))
        dismiss()
    }
}

/// A rounded panel.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Tokens.Spacing.l)
            .background(Tokens.Color.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.l))
    }
}

/// The tour's tip on the Printer tab, once the welcome has closed and a printer is set up.
struct TourPrinterTip: Tip {
    @Parameter(.transient) static var printerConfigured: Bool = false

    var id: String { "tour.printer" }
    var title: Text { Text("Your printer at a glance") }
    var message: Text? { Text("What matters now comes first. Starting a print always goes through a quick check.") }
    var image: Image? { Image(systemName: "printer") }
    var actions: [Action] { [Action(id: "learnMore", title: String(localized: "Learn more"))] }
    var rules: [Rule] {
        [#Rule(TipsSetting.$showsTips) { $0 }, #Rule(Welcome.$seen) { $0 }, #Rule(Self.$printerConfigured) { $0 }]
    }

    /// Follows the printers: one is set up.
    @MainActor static func update(printers: PrinterLibrary = .shared) {
        let configured = printers.selected != nil
        if printerConfigured != configured { printerConfigured = configured }
    }
}
