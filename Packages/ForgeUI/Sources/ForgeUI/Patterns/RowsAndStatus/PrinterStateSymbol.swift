// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A printer state's symbol, moving the way the symbol language says
/// (`SymbolMeaning.printerState(_:)`, drawn by `MeaningSymbol`): idle and not connected still,
/// heating's flame pulsing, printing's printer breathing, paused replaced by pause, done drawing
/// its check on, an error wiggling once. Each state has its own symbol and its printer color
/// (rules 32 and 42). Arriving in a state can play its haptic; with motion reduced the symbol
/// fades and nothing moves on its own (rule 39), and the haptics still play.
///
/// It's decorative: put the state's words beside it, as `PrinterStateBadge` does.
public struct PrinterStateSymbol: View {
    private let state: PrinterStateBadge.State
    private let haptics: Bool

    /// - Parameter haptics: Plays the state's haptic when it changes. Leave it off where several
    ///   symbols change together (a list of printers); turn it on for the one the person watches.
    public init(_ state: PrinterStateBadge.State, haptics: Bool = false) {
        self.state = state
        self.haptics = haptics
    }

    public var body: some View {
        MeaningSymbol(.printerState(state), haptics: haptics)
            .accessibilityHidden(true)
    }
}

public extension PrinterStateBadge.State {
    /// The haptic that marks arriving in this state, from the symbol language: success when a
    /// print finishes, an error when it stops on its own, a firm tap for paused, a soft one when
    /// heating or printing starts; nil where nothing happened to the print (ready, not connected).
    var arrivalFeedback: SensoryFeedback? { SymbolMeaning.printerState(self).feedback }
}

public extension View {
    /// Plays the haptic for arriving in a printer state whenever `state` changes
    /// (`PrinterStateBadge.State.arrivalFeedback`).
    func printerStateFeedback(_ state: PrinterStateBadge.State, isEnabled: Bool = true) -> some View {
        sensoryFeedback(trigger: state) { _, new in isEnabled ? new.arrivalFeedback : nil }
    }
}

#if DEBUG
private struct SymbolTour: View {
    @State private var index = 0
    private let states = PrinterStateBadge.State.allCases

    var body: some View {
        VStack(spacing: Tokens.Spacing.l) {
            PrinterStateSymbol(states[index], haptics: true).font(.largeTitle)
            Button("Next") { index = (index + 1) % states.count }
        }
    }
}

#Preview("State symbols") {
    VStack(spacing: Tokens.Spacing.xl) {
        HStack(spacing: Tokens.Spacing.l) {
            ForEach(PrinterStateBadge.State.allCases, id: \.self) { PrinterStateSymbol($0).font(.title) }
        }
        SymbolTour()
        HStack(spacing: Tokens.Spacing.l) {
            ForEach(PrinterStateBadge.State.allCases, id: \.self) { PrinterStateSymbol($0).font(.title) }
        }
        .motionPolicy(reduced: true)
    }
}
#endif
