// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// The hero's readings as rows, for the accessibility text sizes, where the hero's chips cramp
/// (forge-ios#298): a heater's row opens the temperature sheet when the printer takes targets.
struct PrinterReadingsCardView: View {
    let store: PrinterStore
    let editHeater: (Heater) -> Void
    @Environment(\.displayUnits) private var units

    var body: some View {
        let snapshot = store.snapshot
        let heaters = snapshot.heaters.filter { $0.actual != nil }
        let fan = PrinterStatusHeroView.partCoolingFan(in: snapshot)
        if !heaters.isEmpty || fan != nil || snapshot.speedFactor != nil {
            RowsCard(Text("Readings"), systemImage: "gauge.with.dots.needle.33percent") {
                ForEach(heaters) { heater in
                    let row = LabeledContent {
                        Text(TemperatureRowText.reading(heater, units: units))
                    } label: {
                        Label(heater.title(among: snapshot.heaters), systemImage: heater.systemImage)
                    }
                    if canEdit {
                        Button { editHeater(heater) } label: { row }
                            .buttonStyle(.linkRow)
                    } else {
                        row
                    }
                }
                if let fan {
                    LabeledContent {
                        Text(fan.formatted(.percent.precision(.fractionLength(0))))
                    } label: {
                        Label("Fan", systemImage: "fan.fill")
                    }
                }
                if let speed = snapshot.speedFactor {
                    LabeledContent {
                        Text(speed.formatted(.percent.precision(.fractionLength(0))))
                    } label: {
                        Label("Speed", systemImage: "speedometer")
                    }
                }
            }
            .accessibilityIdentifier("printer.readings")
        }
    }

    private var canEdit: Bool { store.can(.temperatureControlling) && store.link == .connected }
}
