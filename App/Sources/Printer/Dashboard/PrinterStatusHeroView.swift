// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// The Printer tab's hero: the kit's `StatusHero` with the printer's state, its job, a chip per
/// reading and the actions the printer allows, by weight (UI-23). At the accessibility sizes the
/// chips leave the hero for `PrinterReadingsCardView`, where they read as rows (UI-44).
struct PrinterStatusHeroView: View {
    let store: PrinterStore
    let status: PrinterDashboardStatus
    /// Opens the temperature sheet for a heater.
    let editHeater: (Heater) -> Void
    @Environment(\.displayUnits) private var units
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        StatusHero(state: status.state, title: Text(status.title), subtitle: subtitle,
                   stateLabel: status.stateLabel.map { Text($0) }, progress: status.progress,
                   timeLeft: status.timeLeft.map { Text($0) }, message: status.message.map { Text($0) }) {
            if !typeSize.isAccessibilitySize { chips }
        } actions: {
            actions
        }
        .accessibilityIdentifier("printer.hero")
    }

    /// The layer, and when it should be done.
    private var subtitle: Text? {
        let lines = [status.layer, status.finish].compactMap { $0 }
        return lines.isEmpty ? nil : Text(lines.joined(separator: "\n"))
    }

    // MARK: Chips

    @ViewBuilder private var chips: some View {
        let heaters = store.snapshot.heaters
        ForEach(heaters) { heater in
            if canEdit {
                Button { editHeater(heater) } label: { heaterChip(heater, among: heaters) }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text("Sets the \(heater.title(among: heaters).lowercased()) temperature."))
            } else {
                heaterChip(heater, among: heaters)
            }
        }
        if let fan = Self.partCoolingFan(in: store.snapshot) {
            let percent = fan.formatted(.percent.precision(.fractionLength(0)))
            MetricChip(Text("Fan"), value: Text(percent), systemImage: "fan.fill", tint: Color(Tokens.Color.Data.series2),
                       rolling: fan, dial: {
                Gauge(value: min(max(fan, 0), 1)) { Text("Fan") } currentValueLabel: { Text(percent) }
                    .tint(Color(Tokens.Color.Data.series2))
            })
        }
        if let speed = store.snapshot.speedFactor {
            MetricChip(Text("Speed"), value: Text(speed.formatted(.percent.precision(.fractionLength(0)))),
                       systemImage: "speedometer", rolling: speed)
        }
    }

    @ViewBuilder private func heaterChip(_ heater: Heater, among heaters: [Heater]) -> some View {
        if let actual = heater.actual {
            let shown = units.displayed(celsius: actual)
            let scale = heater.scaleCelsius
            MetricChip(Text(heater.title(among: heaters)), value: Text(shown.formatted(.number.precision(.fractionLength(0)))),
                       unit: Text(units.temperatureSymbol), systemImage: heater.systemImage,
                       tint: HeatScale.color(at: heater.heatFraction), rolling: shown, gauge: {
                Gauge(value: min(max(actual, 0), scale), in: 0...scale) { Text(heater.title(among: heaters)) }
                    .tint(Gradient(colors: HeatScale.colors))
            })
        }
    }

    /// The part-cooling fan's speed, 0 to 1, when the printer reports it.
    static func partCoolingFan(in snapshot: PrinterSnapshot) -> Double? {
        snapshot.fans.first { $0.role == .partCooling }?.speed
    }

    private var canEdit: Bool { store.can(.temperatureControlling) && store.link == .connected }

    // MARK: Actions

    @ViewBuilder private var actions: some View {
        if store.can(.jobControlling) {
            switch store.snapshot.job?.state {
            case .printing:
                Button("Pause", systemImage: "pause.fill") { Task { await store.pause() } }
                    .actionButton(.primary)
                    .accessibilityIdentifier("printer.pause")
                stopButton
            case .paused:
                Button("Resume", systemImage: "play.fill") { Task { await store.resume() } }
                    .actionButton(.primary)
                    .accessibilityIdentifier("printer.resume")
                stopButton
            default:
                EmptyView()
            }
        }
        if case .failed = store.link {
            Button("Try Again", systemImage: "arrow.clockwise") { store.retry() }
                .actionButton(.secondary)
                .accessibilityIdentifier("printer.retry")
        }
        if let action = store.recoveryAction {
            Button(Self.title(of: action), systemImage: "arrow.counterclockwise") { Task { await store.recover(action) } }
                .actionButton(.secondary)
                .accessibilityIdentifier("printer.recover")
        }
    }

    private var stopButton: some View {
        StopPrintButton(job: StopPrintButton.job(file: store.snapshot.job?.file, progress: store.progress)) {
            Task { await store.cancel() }
        }
        .actionButton(.secondary)
        .disabled(store.link != .connected)
    }

    static func title(of action: RecoveryAction) -> LocalizedStringKey {
        switch action {
        case .firmwareRestart: "Restart Firmware"
        case .hostRestart: "Restart Host"
        }
    }
}
