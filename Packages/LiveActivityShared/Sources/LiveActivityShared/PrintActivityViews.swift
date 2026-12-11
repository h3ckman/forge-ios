// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI

/// The pieces every presentation of the print Live Activity is built from: the state badge,
/// progress, time left and temperatures. Colours come from the printer-state tokens, the
/// same as the Printer tab's status dot.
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

/// The state badge: a dot and the state's name.
struct PhaseBadge: View {
    let phase: PrintActivityState.Phase

    var body: some View {
        Label {
            Text(PrintActivityStyle.title(phase))
        } icon: {
            Image(systemName: PrintActivityStyle.symbol(phase))
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(PrintActivityStyle.color(phase))
    }
}

/// Time left as a live countdown while printing; the end state otherwise.
struct TimeLeftText: View {
    let state: PrintActivityState

    var body: some View {
        if state.phase == .printing, let end = state.endDate, end > .now {
            Text(timerInterval: Date.now...end, countsDown: true)
                .monospacedDigit()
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

    var body: some View {
        if let end = state.endDate, state.phase == .printing {
            let time = end.formatted(date: .omitted, time: .shortened)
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

/// Nozzle and bed, reading and target.
struct TemperaturesView: View {
    let state: PrintActivityState

    var body: some View {
        HStack(spacing: 12) {
            if let nozzle = state.nozzle {
                reading(nozzle, symbol: "flame", label: LocalizedStringResource("Nozzle", bundle: .module, comment: "Live Activity: nozzle temperature"))
            }
            if let bed = state.bed {
                reading(bed, symbol: "square.stack.3d.down.forward", label: LocalizedStringResource("Bed", bundle: .module, comment: "Live Activity: bed temperature"))
            }
        }
        .font(.caption)
        .monospacedDigit()
    }

    private func reading(_ t: PrintActivityState.Temperature, symbol: String, label: LocalizedStringResource) -> some View {
        Label {
            if let target = t.target, target > 0 {
                Text(verbatim: "\(Int(t.actual.rounded()))° / \(Int(target.rounded()))°")
            } else {
                Text(verbatim: "\(Int(t.actual.rounded()))°")
            }
        } icon: {
            Image(systemName: symbol)
        }
        .accessibilityLabel(Text(label))
    }
}

/// The progress bar, tinted by state.
struct PrintProgressBar: View {
    let state: PrintActivityState

    var body: some View {
        ProgressView(value: state.phase == .finished ? 1 : min(max(state.progress ?? 0, 0), 1))
            .tint(PrintActivityStyle.color(state.phase))
    }
}

/// The Lock Screen (and StandBy, Watch and CarPlay) presentation.
public struct PrintActivityLockScreen: View {
    let info: PrintActivityInfo
    let state: PrintActivityState

    public init(info: PrintActivityInfo, state: PrintActivityState) {
        self.info = info
        self.state = state
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                PhaseBadge(phase: state.phase)
                Spacer()
                Text(info.printerName).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(info.shortFile).font(.headline).lineLimit(1)
                Spacer()
                TimeLeftText(state: state).font(.headline)
            }
            PrintProgressBar(state: state)
            HStack {
                PercentText(progress: state.phase == .finished ? 1 : state.progress)
                LayerText(state: state)
                Spacer()
                EndTimeText(state: state)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            if let message = state.message, state.phase != .printing {
                Text(message).font(.caption).lineLimit(2)
            } else {
                TemperaturesView(state: state).foregroundStyle(.secondary)
            }
        }
        .padding()
    }
}
