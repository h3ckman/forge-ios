// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// How Settings › Notifications shows each kind: its title, the line that explains it (UI-25),
/// and its tile in the printer's state colors.
extension PrintNotificationKind {
    /// The kind in an accessibility id (SWIFT-9): "first-layer".
    var settingsID: String {
        self == .firstLayer ? "first-layer" : rawValue
    }

    var settingsTitle: LocalizedStringResource {
        switch self {
        case .finished: "Print Finished"
        case .failed: "Print Stopped by an Error"
        case .cancelled: "Print Cancelled"
        case .paused: "Print Paused"
        case .firstLayer: "First Layer Done"
        case .ready: "Ready to Print"
        }
    }

    var settingsLine: LocalizedStringResource {
        switch self {
        case .finished: "When a print is done, with how long it took."
        case .failed: "What the printer reported, and why, when Thingforge can tell."
        case .cancelled: "When a print is cancelled, here or on the printer."
        case .paused: "When a print waits for you, such as for new filament."
        case .firstLayer: "A reminder to check the first layer while starting again is cheap."
        case .ready: "When the nozzle and bed reach their temperatures."
        }
    }

    var settingsSymbol: String {
        switch self {
        case .finished: "checkmark.circle.fill"
        case .failed: "exclamationmark.octagon.fill"
        case .cancelled: "xmark.circle.fill"
        case .paused: "pause.circle.fill"
        case .firstLayer: "square.3.layers.3d.bottom.filled"
        case .ready: "flame.fill"
        }
    }

    var settingsColor: Color {
        switch self {
        case .finished: Color(Tokens.Color.Printer.done)
        case .failed: Color(Tokens.Color.Printer.error)
        case .cancelled: Color(Tokens.Color.Printer.offline)
        case .paused: Color(Tokens.Color.Printer.paused)
        case .firstLayer: Color(Tokens.Color.Printer.printing)
        case .ready: Color(Tokens.Color.Printer.heating)
        }
    }
}
