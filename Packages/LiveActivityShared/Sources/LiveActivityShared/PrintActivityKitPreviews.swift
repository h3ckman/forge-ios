// SPDX-License-Identifier: AGPL-3.0-only
#if os(iOS)
import ActivityKit
import ForgeUI
import SwiftUI
import WidgetKit

// The rebuilt activity's previews: every phase in every presentation, with the printer's look
// and without one, and the Lock Screen at an accessibility text size and out of date.

extension PrintActivityAttributes {
    static let previewKit = PrintActivityAttributes(
        info: PrintActivityInfo(printerName: "Ender 3 Pro", file: "gears/planetary-carrier_0.2mm_PLA.gcode"),
        look: PrintActivityLook(color: "teal", symbol: "cube.fill"), usesKitLook: true)
    static let previewKitNoLook = PrintActivityAttributes(
        info: PrintActivityInfo(printerName: "Voron 2.4", file: "benchy.gcode"), usesKitLook: true)
}

extension PrintActivityState {
    static let previewCancelled = PrintActivityState(phase: .cancelled, progress: 0.31, layer: 44, layerCount: 140)

    static let previewAll: [PrintActivityState] = [
        .previewPrinting, .previewEstimated, .previewPaused, .previewFinished, .previewCancelled, .previewFailed, .previewOffline,
    ]
}

#Preview("Kit · Lock Screen", as: .content, using: PrintActivityAttributes.previewKit) {
    PrintActivityWidget()
} contentStates: {
    PrintActivityState.previewPrinting
    PrintActivityState.previewEstimated
    PrintActivityState.previewPaused
    PrintActivityState.previewFinished
    PrintActivityState.previewCancelled
    PrintActivityState.previewFailed
    PrintActivityState.previewOffline
}

#Preview("Kit · Lock Screen, no look", as: .content, using: PrintActivityAttributes.previewKitNoLook) {
    PrintActivityWidget()
} contentStates: {
    PrintActivityState.previewPrinting
    PrintActivityState.previewPaused
    PrintActivityState.previewFailed
}

#Preview("Kit · Island compact", as: .dynamicIsland(.compact), using: PrintActivityAttributes.previewKit) {
    PrintActivityWidget()
} contentStates: {
    PrintActivityState.previewPrinting
    PrintActivityState.previewEstimated
    PrintActivityState.previewPaused
    PrintActivityState.previewFinished
    PrintActivityState.previewCancelled
    PrintActivityState.previewFailed
    PrintActivityState.previewOffline
}

#Preview("Kit · Island minimal", as: .dynamicIsland(.minimal), using: PrintActivityAttributes.previewKit) {
    PrintActivityWidget()
} contentStates: {
    PrintActivityState.previewPrinting
    PrintActivityState.previewEstimated
    PrintActivityState.previewPaused
    PrintActivityState.previewFinished
    PrintActivityState.previewCancelled
    PrintActivityState.previewFailed
    PrintActivityState.previewOffline
}

#Preview("Kit · Island expanded", as: .dynamicIsland(.expanded), using: PrintActivityAttributes.previewKit) {
    PrintActivityWidget()
} contentStates: {
    PrintActivityState.previewPrinting
    PrintActivityState.previewEstimated
    PrintActivityState.previewPaused
    PrintActivityState.previewFinished
    PrintActivityState.previewCancelled
    PrintActivityState.previewFailed
    PrintActivityState.previewOffline
}

#Preview("Kit · Island, no look", as: .dynamicIsland(.expanded), using: PrintActivityAttributes.previewKitNoLook) {
    PrintActivityWidget()
} contentStates: {
    PrintActivityState.previewPrinting
    PrintActivityState.previewFailed
}

#Preview("Kit · Lock Screen, large text and stale") {
    ScrollView {
        VStack(spacing: Tokens.Spacing.l) {
            ForEach(Array(PrintActivityState.previewAll.enumerated()), id: \.offset) { _, state in
                PrintActivityLockScreenView(attributes: .previewKit, state: state)
                    .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.xl))
            }
            PrintActivityLockScreenView(attributes: .previewKit, state: .previewPrinting, isStale: true)
                .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.xl))
        }
        .padding()
    }
    .environment(\.dynamicTypeSize, .accessibility3)
}
#endif
