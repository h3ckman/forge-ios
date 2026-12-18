// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// The last minute of each heater's temperatures, a chart each, with a row per heater under
/// them that opens the temperature sheet (the hero's chips may be off screen). Shown once there
/// are readings.
struct PrinterTemperaturesCardView: View {
    let store: PrinterStore
    let editHeater: (Heater) -> Void
    @Environment(\.displayUnits) private var units

    var body: some View {
        let heaters = store.snapshot.heaters
        let series = heaters.compactMap(series)
        if !series.isEmpty {
            GroupBox {
                TemperatureChart(series)
                CardRows {
                    ForEach(heaters) { heater in
                        let row = LabeledContent {
                            Text(TemperatureRowText.reading(heater, units: units)).monospacedDigit()
                        } label: {
                            Text(heater.title(among: heaters))
                        }
                        if canEdit {
                            Button { editHeater(heater) } label: { row }
                                .buttonStyle(.linkRow)
                                .accessibilityHint(Text("Sets the \(heater.title(among: heaters).lowercased()) temperature."))
                        } else {
                            row
                        }
                    }
                }
            } label: {
                Label("Temperatures · Last Minute", systemImage: "thermometer.medium")
                    .accessibilityAddTraits(.isHeader)
            }
            .groupBoxStyle(.card())
            .accessibilityIdentifier("printer.temperatures")
        }
    }

    private var canEdit: Bool { store.can(.temperatureControlling) && store.link == .connected }

    private func series(_ heater: Heater) -> TemperatureSeries? {
        let readings = store.readings.readings(of: heater.id)
        guard !readings.isEmpty else { return nil }
        let title = heater.title(among: store.snapshot.heaters)
        let target = heater.target.flatMap { $0 > 0 ? $0 : nil }
        return TemperatureSeries(id: heater.id, name: Text(title), readings: readings.map(units.displayed(celsius:)),
                                 target: target.map(units.displayed(celsius:)),
                                 color: HeatScale.color(at: Self.seriesShade(heater.role)),
                                 value: Text(heater.actual.map(units.temperature) ?? "–"),
                                 targetLabel: target.map { Text("Target \(units.temperature($0))") })
    }

    /// Each kind of heater keeps its own shade of the heat scale, hottest for the nozzle.
    private static func seriesShade(_ role: HeaterRole) -> Double {
        switch role {
        case .nozzle: 1
        case .bed: 0.66
        case .chamber, .other: 0.33
        }
    }
}
