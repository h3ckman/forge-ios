// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The nozzle and the bed, reading and target, each with its symbol in the heat scale's color
/// (rule 32), as the kit's print status snippet draws its heaters.
struct PrintActivityHeatersView: View {
    let state: PrintActivityState

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            if let nozzle = state.nozzle {
                reading(nozzle, symbol: "flame.fill", scale: 270,
                        name: LocalizedStringResource("Nozzle", bundle: .module, comment: "Live Activity: nozzle temperature"))
            }
            if let bed = state.bed {
                reading(bed, symbol: "square.3.layers.3d.bottom.filled", scale: 120,
                        name: LocalizedStringResource("Bed", bundle: .module, comment: "Live Activity: bed temperature"))
            }
        }
        .monospacedDigit()
    }

    private func reading(_ reading: PrintActivityState.Temperature, symbol: String, scale: Double,
                         name: LocalizedStringResource) -> some View {
        let value = PrintActivityStyle.temperature(reading)
        return Label {
            Text(verbatim: value)
        } icon: {
            Image(systemName: symbol).foregroundStyle(HeatScale.color(at: PrintActivityStyle.heat(reading, scale: scale)))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(name))
        .accessibilityValue(Text(verbatim: value))
    }
}
