// SPDX-License-Identifier: AGPL-3.0-only
#if os(iOS)
import ActivityKit
import SwiftUI
import WidgetKit

/// The print Live Activity: Lock Screen, Dynamic Island (compact, minimal, expanded), and
/// the places iOS mirrors them (StandBy, a paired Watch, CarPlay). Lives in the package so
/// the widget extension stays a one-line bundle and the previews sit beside the views.
public struct PrintActivityWidget: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
        ActivityConfiguration(for: PrintActivityAttributes.self) { context in
            Group {
                if context.attributes.usesKitLook == true {
                    PrintActivityLockScreenView(attributes: context.attributes, state: context.state, isStale: context.isStale)
                } else {
                    PrintActivityLockScreen(info: context.attributes.info, state: context.state)
                }
            }
            .activityBackgroundTint(nil)
            .widgetURL(PrintActivityLinks.printer)
        } dynamicIsland: { context in
            context.attributes.usesKitLook == true ? Self.kitIsland(context) : Self.island(context)
        }
    }

    /// Today's Dynamic Island, in the state colors.
    private static func island(_ context: ActivityViewContext<PrintActivityAttributes>) -> DynamicIsland {
        let state = context.state
        let info = context.attributes.info
        return DynamicIsland {
            DynamicIslandExpandedRegion(.leading) {
                VStack(alignment: .leading, spacing: 4) {
                    PhaseBadge(phase: state.phase)
                    PercentText(progress: state.phase == .finished ? 1 : state.progress).font(.title2.weight(.semibold))
                }
            }
            DynamicIslandExpandedRegion(.trailing) {
                VStack(alignment: .trailing, spacing: 4) {
                    Text(info.printerName).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    TimeLeftText(state: state).font(.title2.weight(.semibold))
                }
            }
            DynamicIslandExpandedRegion(.center) {
                Text(info.shortFile).font(.headline).lineLimit(1)
            }
            DynamicIslandExpandedRegion(.bottom) {
                VStack(spacing: 6) {
                    PrintProgressBar(state: state)
                    HStack {
                        LayerText(state: state)
                        Spacer()
                        if let message = state.message, state.phase != .printing {
                            Text(message).lineLimit(1)
                        } else {
                            TemperaturesView(state: state)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
        } compactLeading: {
            Image(systemName: PrintActivityStyle.symbol(state.phase))
                .foregroundStyle(PrintActivityStyle.color(state.phase))
        } compactTrailing: {
            if state.phase == .printing, state.endDate != nil {
                TimeLeftText(state: state).frame(maxWidth: 56)
            } else {
                PercentText(progress: state.phase == .finished ? 1 : state.progress)
            }
        } minimal: {
            ProgressView(value: min(max(state.phase == .finished ? 1 : state.progress ?? 0, 0), 1)) {
                Image(systemName: PrintActivityStyle.symbol(state.phase))
            }
            .progressViewStyle(.circular)
            .tint(PrintActivityStyle.color(state.phase))
        }
        .keylineTint(PrintActivityStyle.islandColor(state.phase))
        .widgetURL(PrintActivityLinks.printer)
    }
}

/// Where tapping the activity goes.
public enum PrintActivityLinks {
    /// The Printer tab.
    public static let printer = URL(string: "forge://printer")!
}

// MARK: - Previews

extension PrintActivityAttributes {
    static let preview = PrintActivityAttributes(info: PrintActivityInfo(printerName: "Ender 3 Pro", file: "gears/planetary-carrier_0.2mm_PLA.gcode"))
}

extension PrintActivityState {
    static let previewPrinting = PrintActivityState(
        phase: .printing, progress: 0.42, layer: 57, layerCount: 140, endsAt: Date.now.addingTimeInterval(5_400).timeIntervalSince1970,
        nozzle: .init(actual: 214.6, target: 215), bed: .init(actual: 60.1, target: 60))
    static let previewEstimated = PrintActivityState(
        phase: .printing, progress: 0.08, layer: 2, layerCount: 140, endsAt: Date.now.addingTimeInterval(14_000).timeIntervalSince1970,
        endIsEstimate: true, nozzle: .init(actual: 215, target: 215), bed: .init(actual: 60, target: 60))
    static let previewPaused = PrintActivityState(
        phase: .paused, progress: 0.63, layer: 88, layerCount: 140, nozzle: .init(actual: 180, target: 0), bed: .init(actual: 59.8, target: 60),
        message: "Filament runout")
    static let previewFinished = PrintActivityState(phase: .finished, progress: 1, layer: 140, layerCount: 140,
                                                    nozzle: .init(actual: 48, target: 0), bed: .init(actual: 41, target: 0))
    static let previewFailed = PrintActivityState(
        phase: .failed, progress: 0.71, layer: 99, layerCount: 140,
        message: "Klipper stopped the print: the nozzle reading dropped 27 °C in one second at full power. Check the thermistor wiring.")
    static let previewOffline = PrintActivityState(phase: .offline, progress: 0.42, layer: 57, layerCount: 140,
                                                   nozzle: .init(actual: 214.6, target: 215), bed: .init(actual: 60.1, target: 60))
}

#Preview("Lock Screen", as: .content, using: PrintActivityAttributes.preview) {
    PrintActivityWidget()
} contentStates: {
    PrintActivityState.previewPrinting
    PrintActivityState.previewEstimated
    PrintActivityState.previewPaused
    PrintActivityState.previewFinished
    PrintActivityState.previewFailed
    PrintActivityState.previewOffline
}

#Preview("Island compact", as: .dynamicIsland(.compact), using: PrintActivityAttributes.preview) {
    PrintActivityWidget()
} contentStates: {
    PrintActivityState.previewPrinting
    PrintActivityState.previewPaused
    PrintActivityState.previewFinished
    PrintActivityState.previewFailed
}

#Preview("Island minimal", as: .dynamicIsland(.minimal), using: PrintActivityAttributes.preview) {
    PrintActivityWidget()
} contentStates: {
    PrintActivityState.previewPrinting
    PrintActivityState.previewPaused
    PrintActivityState.previewFailed
}

#Preview("Island expanded", as: .dynamicIsland(.expanded), using: PrintActivityAttributes.preview) {
    PrintActivityWidget()
} contentStates: {
    PrintActivityState.previewPrinting
    PrintActivityState.previewEstimated
    PrintActivityState.previewPaused
    PrintActivityState.previewFinished
    PrintActivityState.previewFailed
}
#endif
