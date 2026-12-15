// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A printer state's symbol, moving the way the symbol language says (forge
/// `docs/plans/polish/00-phase-0.md`, "Symbols"):
/// - idle and not connected: still;
/// - heating: `flame`, its color rising from the base to the tip, again and again;
/// - printing: `printer`, breathing;
/// - paused: the printer replaced by `pause`;
/// - finished: a check drawn on;
/// - error: `exclamationmark.triangle`, wiggling once when it arrives.
///
/// Each state has its own symbol and the state's printer color (rule 32), so color is never the
/// only cue (rule 42). Arriving in a state can play its haptic (`printerStateFeedback(_:)`). With
/// motion reduced, or our motion speed at 0, the symbol changes with a fade and nothing moves on
/// its own (rule 39); the haptics still play.
///
/// It's decorative: put the state's words beside it, as `PrinterStateBadge` does.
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
            switch state {
            case .heating:
                RisingSymbol(systemImage: Self.systemImage(.heating), color: color, moves: moves)
                    .transition(moves ? AnyTransition(SymbolEffectTransition.symbolEffect(.appear.up.byLayer)) : .opacity)
            case .done:
                symbol(.done)
                    .transition(moves ? AnyTransition(SymbolEffectTransition.symbolEffect(.drawOn.byLayer)) : .opacity)
            default:
                symbol(state)
                    .contentTransition(moves ? .symbolEffect(.replace.magic(fallback: .downUp.byLayer)) : .opacity)
                    .symbolEffect(.breathe.plain.byLayer, options: .repeat(.continuous), isActive: moves && state == .printing)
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

    private var color: Color { Color(state.color) }

    private func symbol(_ state: PrinterStateBadge.State) -> some View {
        Image(systemName: Self.systemImage(state))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(Color(state.color))
    }

    private static func systemImage(_ state: PrinterStateBadge.State) -> String { state.systemImage }
}

/// A symbol whose color rises from its base to its tip in three steps, holds, and starts again:
/// heating's motion. The symbol is drawn twice, a faint copy under a full-color one revealed
/// from the bottom, since `flame` has no variable-color layers for `.variableColor` to light.
/// Still and full color when it doesn't move.
private struct RisingSymbol: View {
    let systemImage: String
    let color: Color
    let moves: Bool
    @Environment(\.forgeMotion) private var motion

    private enum Level: CaseIterable {
        case base, middle, tip

        var height: Double {
            switch self {
            case .base: 0.3
            case .middle: 0.62
            case .tip: 1
            }
        }

        /// The step into this level; back to the base after holding at the tip.
        var animation: Animation {
            switch self {
            case .base: .forge(duration: Tokens.Motion.Duration.standard, easing: Tokens.Motion.Easing.accelerate)
                .delay(Tokens.Motion.Duration.slow)
            case .middle, .tip: .forge(duration: Tokens.Motion.Duration.slow, easing: Tokens.Motion.Easing.decelerate)
            }
        }
    }

    var body: some View {
        let image = Image(systemName: systemImage).symbolRenderingMode(.hierarchical)
        if moves {
            image
                .foregroundStyle(color.opacity(0.3))
                .overlay {
                    image
                        .foregroundStyle(color)
                        .phaseAnimator(Level.allCases) { content, level in
                            content.mask(alignment: .bottom) {
                                Rectangle().scaleEffect(x: 1, y: level.height, anchor: .bottom)
                            }
                        } animation: { level in
                            motion.resolve(level.animation)
                        }
                }
        } else {
            image.foregroundStyle(color)
        }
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
        HStack(spacing: Tokens.Spacing.l) {
            ForEach(PrinterStateBadge.State.allCases, id: \.self) { PrinterStateSymbol($0).font(.title) }
        }
        .motionPolicy(reduced: true)
    }
}
#endif
