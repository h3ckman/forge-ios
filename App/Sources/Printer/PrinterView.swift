// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import PrinterKit

/// The Printer tab (forge-ios#4). The layout follows the printer's state rather than a card
/// wall: what matters now comes first (forge docs/research/ux-landscape.md › Printer tab).
struct PrinterView: View {
    @AppStorage("printer.url") private var printerURL = ""
    @State private var store = PrinterStore()

    var body: some View {
        content
            // Here, not on the dashboard: the dashboard replaces the empty state when the
            // address is saved, and the connection must not depend on which one is showing.
            .task(id: printerURL) {
                if printerURL.isEmpty { await store.disconnect() } else { store.connect(to: printerURL) }
            }
    }

    @ViewBuilder private var content: some View {
        if printerURL.isEmpty {
            ContentUnavailableView {
                Label("Connect a printer", systemImage: "printer")
            } description: {
                Text("Any Klipper printer with Moonraker, for example forge-pi.local.")
            } actions: {
                NavigationLink("Connect") { PrinterConnectionForm() }
                    .buttonStyle(.borderedProminent)
            }
        } else {
            PrinterDashboard(store: store)
        }
    }
}

private struct PrinterDashboard: View {
    let store: PrinterStore
    @Environment(\.workspaceLayout) private var layout
    @State private var editing: PrinterStore.HeaterID?
    @State private var confirmingCancel = false

    var body: some View {
        ScrollView {
            if layout == .compact {
                VStack(spacing: 12) { status; job; temperatures; controls }
                    .padding()
            } else {
                HStack(alignment: .top, spacing: 16) {
                    VStack(spacing: 12) { status; job }
                    VStack(spacing: 12) { temperatures; controls }
                }
                .padding()
            }
        }
        .background(Color(.systemGroupedBackground))
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                HoldToStopButton { Task { await store.emergencyStop() } }
                    .disabled(store.link != .connected)
            }
        }
        .sheet(item: $editing) { heater in
            TemperatureSheet(heater: heater, current: target(of: heater)) { value in
                Task { await store.setTarget(heater, celsius: value) }
            }
            .presentationDetents([.medium])
        }
        .confirmationDialog("Cancel this print?", isPresented: $confirmingCancel, titleVisibility: .visible) {
            Button("Cancel print", role: .destructive) { Task { await store.cancel() } }
            Button("Keep printing", role: .cancel) {}
        } message: {
            Text("\(store.state.print.filename ?? "The current file") at \(percent(store.progress)). This can't be undone.")
        }
    }

    // MARK: Cards

    private var status: some View {
        Card {
            HStack {
                Circle().fill(stateColor).frame(width: 10, height: 10)
                Text(stateTitle).font(.headline)
                Spacer()
                Text(linkText).font(.caption).foregroundStyle(.secondary)
            }
            if case .failed = store.link {
                Button("Try again", systemImage: "arrow.clockwise") { store.retry() }
                    .buttonStyle(.bordered)
            }
            if let message = klippyMessage {
                Text(message).font(.callout).foregroundStyle(.secondary)
                if store.state.klippy.state == .shutdown || store.state.klippy.state == .error {
                    Button("Restart firmware") { Task { await store.firmwareRestart() } }
                        .buttonStyle(.bordered)
                }
            }
            if let error = store.lastError {
                Label(error, systemImage: "exclamationmark.triangle").font(.callout).foregroundStyle(.orange)
            }
        }
    }

    @ViewBuilder private var job: some View {
        let p = store.state.print
        if store.hasJob || p.state == .complete {
            Card {
                Text(p.filename ?? "Untitled").font(.headline).lineLimit(2)
                ProgressView(value: store.progress ?? (p.state == .complete ? 1 : 0))
                HStack {
                    Text(percent(store.progress ?? (p.state == .complete ? 1 : 0))).monospacedDigit()
                    Spacer()
                    if let left = store.timeLeft {
                        VStack(alignment: .trailing) {
                            Text("\(Duration.seconds(left).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))) left")
                            Text("done ~\(Date.now.addingTimeInterval(left).formatted(date: .omitted, time: .shortened)) · from file progress")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                if let layer = p.currentLayer, let total = p.totalLayers {
                    Text("Layer \(layer) of \(total)").font(.callout).foregroundStyle(.secondary)
                }
            }
        } else if store.link == .connected {
            Card {
                Text("Ready").font(.headline)
                Text("Start prints from Files or a project; Print again comes with the files list.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var temperatures: some View {
        Card {
            Text("Temperatures").font(.headline)
            heaterRow("Hotend", heater: store.state.extruder, id: .extruder)
            Divider()
            heaterRow("Bed", heater: store.state.heaterBed, id: .bed)
        }
    }

    @ViewBuilder private var controls: some View {
        if store.hasJob {
            Card {
                HStack {
                    if store.isPaused {
                        Button("Resume", systemImage: "play.fill") { Task { await store.resume() } }
                            .buttonStyle(.borderedProminent)
                    } else {
                        Button("Pause", systemImage: "pause.fill") { Task { await store.pause() } }
                            .buttonStyle(.bordered)
                    }
                    Spacer()
                    Button("Cancel", systemImage: "xmark", role: .destructive) { confirmingCancel = true }
                        .buttonStyle(.bordered)
                }
            }
        }
    }

    private func heaterRow(_ name: String, heater: Heater, id: PrinterStore.HeaterID) -> some View {
        Button { editing = id } label: {
            HStack {
                Text(name)
                Spacer()
                Text(celsius(heater.temperature)).monospacedDigit()
                Text("/ \(heater.target.map { $0 > 0 ? celsius($0) : "off" } ?? "–")")
                    .foregroundStyle(.secondary).monospacedDigit()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(store.link != .connected)
        .accessibilityHint("Set the \(name.lowercased()) temperature")
    }

    // MARK: Text

    private var stateTitle: String {
        switch store.state.klippy.state {
        case .shutdown: return "Shut down"
        case .error: return "Klipper error"
        case .startup: return "Starting up"
        case .disconnected: return "Klipper disconnected"
        default: break
        }
        switch store.state.print.state {
        case .printing: return "Printing"
        case .paused: return "Paused"
        case .complete: return "Finished"
        case .cancelled: return "Cancelled"
        case .error: return "Print error"
        default: return store.link == .connected ? "Ready" : "Not connected"
        }
    }

    private var stateColor: Color {
        if store.link != .connected { return .gray }
        switch store.state.klippy.state {
        case .shutdown, .error: return .red
        case .ready: break
        default: return .orange
        }
        switch store.state.print.state {
        case .printing: return .blue
        case .paused: return .orange
        case .error: return .red
        default: return .green
        }
    }

    private var linkText: String {
        switch store.link {
        case .idle: "Offline"
        case .connecting: "Connecting…"
        case .connected: store.address
        case .reconnecting(let n): "Reconnecting (\(n))…"
        case .failed: "Can't connect"
        }
    }

    private var klippyMessage: String? {
        if case .failed(let why) = store.link { return why }
        guard let s = store.state.klippy.state, s != .ready else { return nil }
        return store.state.klippy.message
    }

    private func celsius(_ v: Double?) -> String { v.map { "\(Int($0.rounded()))°" } ?? "–" }
    private func percent(_ v: Double?) -> String { (v ?? 0).formatted(.percent.precision(.fractionLength(0))) }
    private func target(of id: PrinterStore.HeaterID) -> Double {
        (id == .extruder ? store.state.extruder.target : store.state.heaterBed.target) ?? 0
    }
}

extension PrinterStore.HeaterID: Identifiable {
    var id: String { rawValue }
    var title: String { self == .extruder ? "Hotend" : "Bed" }
    /// Presets from Alex's tuned profiles (PLA+ first layer 205/65; PETG 235/80).
    var presets: [(String, Double)] { self == .extruder ? [("Off", 0), ("PLA+", 205), ("PETG", 235)] : [("Off", 0), ("PLA+", 65), ("PETG", 80)] }
    var maximum: Double { self == .extruder ? 270 : 120 }
}

/// Set a heater by keypad and presets: no free slider (UX review).
private struct TemperatureSheet: View {
    let heater: PrinterStore.HeaterID
    let current: Double
    let apply: (Double) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("°C", text: $text).keyboardType(.numberPad).font(.title2.monospacedDigit())
                } footer: {
                    Text("0 turns it off. Up to \(Int(heater.maximum))°C.")
                }
                Section("Presets") {
                    HStack {
                        ForEach(heater.presets, id: \.0) { name, value in
                            Button("\(name)\(value > 0 ? " \(Int(value))°" : "")") { set(value) }
                                .buttonStyle(.bordered)
                        }
                    }
                }
            }
            .navigationTitle(heater.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Set") { if let v = Double(text) { set(v) } }.disabled(Double(text) == nil)
                }
            }
            .onAppear { text = current > 0 ? String(Int(current)) : "" }
        }
    }

    private func set(_ value: Double) {
        apply(min(max(0, value), heater.maximum))
        dismiss()
    }
}

/// Emergency stop: press and hold for a second, with a ring filling up and a haptic.
/// Never a stray tap (UX review); never in widgets or the Live Activity.
private struct HoldToStopButton: View {
    let action: () -> Void
    @State private var progress = 0.0
    @State private var fired = 0

    var body: some View {
        Image(systemName: "exclamationmark.octagon.fill")
            .font(.title3)
            .foregroundStyle(.red)
            .padding(4)
            .overlay {
                Circle().trim(from: 0, to: progress)
                    .stroke(.red, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .onLongPressGesture(minimumDuration: 1.0) {
                fired += 1
                action()
                progress = 0
            } onPressingChanged: { pressing in
                withAnimation(pressing ? .linear(duration: 1.0) : .easeOut(duration: 0.15)) { progress = pressing ? 1 : 0 }
            }
            .sensoryFeedback(.impact(weight: .heavy), trigger: fired)
            .accessibilityElement()
            .accessibilityLabel("Emergency stop")
            .accessibilityHint("Press and hold for one second. Stops the printer immediately.")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(named: "Emergency stop") { fired += 1; action() }
    }
}

/// A rounded panel.
private struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(.background, in: RoundedRectangle(cornerRadius: 14))
    }
}
