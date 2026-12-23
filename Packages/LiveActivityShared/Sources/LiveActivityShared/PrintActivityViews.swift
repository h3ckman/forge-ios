// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI

/// The pieces every presentation of the print Live Activity is built from: the state's color,
/// symbol and word, progress, time left and the layer. Colors come from the printer-state
/// tokens, the same as the Printer tab's status dot.
public enum PrintActivityStyle {
    public static func color(_ phase: PrintActivityState.Phase) -> AdaptiveColor {
        switch phase {
        case .printing: Tokens.Color.Printer.printing
        case .paused: Tokens.Color.Printer.paused
        case .finished: Tokens.Color.Printer.done
        case .cancelled: Tokens.Color.Printer.idle
        case .failed: Tokens.Color.Printer.error
        case .offline: Tokens.Color.Printer.offline
        }
    }

    /// The Dynamic Island is always dark.
    public static func islandColor(_ phase: PrintActivityState.Phase) -> Color {
        Color(color(phase).resolved(dark: true, increasedContrast: false))
    }

    public static func symbol(_ phase: PrintActivityState.Phase) -> String {
        switch phase {
        case .printing: "printer.fill"
        case .paused: "pause.circle.fill"
        case .finished: "checkmark.circle.fill"
        case .cancelled: "xmark.circle.fill"
        case .failed: "exclamationmark.triangle.fill"
        case .offline: "wifi.slash"
        }
    }

    public static func title(_ phase: PrintActivityState.Phase) -> LocalizedStringResource {
        switch phase {
        case .printing: LocalizedStringResource("Printing", bundle: .module, comment: "Live Activity: printer state")
        case .paused: LocalizedStringResource("Paused", bundle: .module, comment: "Live Activity: printer state")
        case .finished: LocalizedStringResource("Finished", bundle: .module, comment: "Live Activity: printer state")
        case .cancelled: LocalizedStringResource("Cancelled", bundle: .module, comment: "Live Activity: printer state")
        case .failed: LocalizedStringResource("Stopped", bundle: .module, comment: "Live Activity: printer state, the print failed")
        case .offline: LocalizedStringResource("Not connected", bundle: .module, comment: "Live Activity: printer state")
        }
    }
}

/// Time left as a live countdown while printing; the end state otherwise.
struct TimeLeftText: View {
    let state: PrintActivityState
    @Environment(\.printActivityNow) private var fixedNow

    var body: some View {
        if PrintActivityAnswerView.countsDown(state, now: fixedNow ?? .now), let end = state.endDate {
            CountdownText(end: end)
        } else if state.phase == .paused {
            Text("Paused", bundle: .module, comment: "Live Activity: time left while paused")
        } else if state.phase.isFinal {
            Text(PrintActivityStyle.title(state.phase))
        } else {
            Text(verbatim: "–")
        }
    }
}

/// "Done ~14:32" (or "about" when worked out from file progress).
struct EndTimeText: View {
    let state: PrintActivityState
    @Environment(\.timeZone) private var timeZone

    var body: some View {
        if let end = state.endDate, state.phase == .printing {
            let time = end.formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: timeZone))
            if state.endIsEstimate {
                Text("Done about \(time)", bundle: .module, comment: "Live Activity: estimated end time, from file progress")
            } else {
                Text("Done \(time)", bundle: .module, comment: "Live Activity: the printer's estimated end time")
            }
        }
    }
}

struct PercentText: View {
    let progress: Double?

    var body: some View {
        Text((progress ?? 0).formatted(.percent.precision(.fractionLength(0))))
            .monospacedDigit()
    }
}

struct LayerText: View {
    let state: PrintActivityState

    var body: some View {
        if let layer = state.layer, let total = state.layerCount {
            Text("Layer \(layer) of \(total)", bundle: .module, comment: "Live Activity: current layer and the total")
        } else if let layer = state.layer {
            Text("Layer \(layer)", bundle: .module, comment: "Live Activity: current layer")
        }
    }
}
