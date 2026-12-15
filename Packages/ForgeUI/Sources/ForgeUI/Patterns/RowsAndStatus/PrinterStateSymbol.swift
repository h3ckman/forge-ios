// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A printer state's symbol, moving the way the symbol language says (forge
/// `docs/plans/polish/00-phase-0.md`, "Symbols"): idle and offline are still, heating breathes,
/// printing lights its layers one after another, paused replaces the symbol, done draws its
/// check on, and an error wiggles once. Each change can carry its haptic
/// (`printerStateFeedback(_:)`).
///
/// It's colored by the state's printer color token (rule 32), and every state has its own symbol, so
/// color is never the only cue (rule 42). With motion reduced the symbol changes with a fade
/// and nothing moves on its own (rule 39).
public struct PrinterStateSymbol: View {
    private let state: PrinterStateBadge.State
    private let haptics: Bool
    @Environment(\.forgeMotion) private var motion
    @State private var errorArrivals = 0

    /// - Parameter haptics: Plays the state's haptic when it changes. Leave it off where several
    ///   symbols change together (a list of printers); turn it on for the one the person watches.
    public init(_ state: PrinterStateBadge.State, haptics: Bool = false) {
        self.state = state
        self.haptics = haptics
    }

    public var body: some View {
        let moves = !motion.reduced && motion.speed > 0
        ZStack {
            if state == .done {
                symbol(.done)
                    .transition(moves ? AnyTransition(SymbolEffectTransition.symbolEffect(.drawOn.byLayer)) : .opacity)
            } else {
                symbol(state)
                    .contentTransition(moves ? .symbolEffect(.replace.magic(fallback: .downUp.byLayer)) : .opacity)
                    .symbolEffect(.breathe.pulse.byLayer, options: .repeat(.continuous),
                                  isActive: moves && state == .heating)
                    .symbolEffect(.variableColor.iterative.dimInactiveLayers.nonReversing, options: .repeat(.continuous),
                                  isActive: moves && state == .printing)
                    .symbolEffect(.wiggle.byLayer, options: .nonRepeating, value: moves ? errorArrivals : 0)
                    .transition(.opacity)
            }
        }
        .animation(motion.resolve(.forge()), value: state)
        .onChange(of: state) { _, new in
            if new == .error { errorArrivals += 1 }
        }
        .printerStateFeedback(state, isEnabled: haptics)
        .accessibilityHidden(true)
    }

    private func symbol(_ state: PrinterStateBadge.State) -> some View {
        Image(systemName: state.systemImage)
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(Color(state.color))
    }
}

public extension PrinterStateBadge.State {
    /// The haptic that marks arriving in this state: success when a print finishes, an error
    /// when it stops on its own, a firm tap for paused, a soft one when heating or printing
    /// starts; nil where nothing happened to the print (ready, not connected).
    var arrivalFeedback: SensoryFeedback? {
        switch self {
        case .done: .success
        case .error: .error
        case .paused: .impact(weight: .medium)
        case .heating, .printing: .impact(flexibility: .soft, intensity: 0.6)
        case .idle, .offline: nil
        }
    }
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
    }
}
#endif
