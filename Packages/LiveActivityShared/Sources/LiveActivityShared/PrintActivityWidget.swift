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
            PrintActivityLockScreenView(attributes: context.attributes, state: context.state, isStale: context.isStale)
                .activityBackgroundTint(nil)
                .widgetURL(PrintActivityLinks.printer)
        } dynamicIsland: { context in
            Self.kitIsland(context)
        }
    }
}

/// Where tapping the activity goes.
public enum PrintActivityLinks {
    /// The Printer tab.
    public static let printer = URL(string: "forge://printer")!
}

// MARK: - Previews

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

#endif
