// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Draws a `SymbolMeaning`: its symbol and coloring, its SF Symbol effect, its Reduce Motion
/// version and its haptic. Size and weight come from the font, as for any symbol.
///
/// The effects are Apple's own (`symbolEffect`, symbol content transitions), played at the
/// motion policy's speed. With motion reduced (rule 39) nothing moves on its own, a new symbol
/// fades in, and values land at once; the symbol and its color still say what's happening.
public struct MeaningSymbol: View {
    private let meaning: SymbolMeaning
    private let trigger: Int
    private let haptics: Bool
    @Environment(\.forgeMotion) private var motion
    @State private var arrivals = 0

    /// - Parameters:
    ///   - trigger: Plays the one-time effect again when it changes: the bounce, the wiggle,
    ///     the check drawing on.
    ///   - haptics: Plays the meaning's haptic when its moment changes. Leave it off where
    ///     several symbols change together (a list of printers); turn it on for the one the
    ///     person watches.
    public init(_ meaning: SymbolMeaning, trigger: Int = 0, haptics: Bool = false) {
        self.meaning = meaning
        self.trigger = trigger
        self.haptics = haptics
    }

    private var moves: Bool { !motion.reduced && motion.speed > 0 }

    private var options: SymbolEffectOptions { motion.speed == 1 ? .default : .speed(max(motion.speed, 0.01)) }

    private var variableValue: Double? {
        if case .value(let value) = meaning.behavior { return value }
        return nil
    }

    private var rotation: Double? {
        if case .rotating(let speed) = meaning.behavior { return speed }
        return nil
    }

    public var body: some View {
        ZStack {
            if meaning.behavior == .drawnOn {
                styled
                    .id("\(meaning.glyph.name)-\(trigger)")
                    .transition(moves ? .asymmetric(insertion: AnyTransition(SymbolEffectTransition.symbolEffect(.drawOn.byLayer, options: options)),
                                                    removal: .identity)
                                      : .opacity)
            } else {
                styled
                    .contentTransition(moves ? .symbolEffect(.replace.magic(fallback: .downUp.byLayer), options: options) : .opacity)
                    .symbolEffect(.pulse.wholeSymbol, options: options.repeat(.continuous),
                                  isActive: moves && meaning.behavior == .pulsing)
                    .symbolEffect(.breathe.plain.byLayer, options: options.repeat(.continuous),
                                  isActive: moves && meaning.behavior == .breathing)
                    .symbolEffect(.rotate.byLayer, options: options.speed(rotationSpeed).repeat(.continuous),
                                  isActive: moves && (rotation ?? 0) > 0)
                    .symbolEffect(.wiggle.byLayer, options: options.nonRepeating,
                                  value: moves && meaning.behavior == .wigglesOnce ? arrivals &+ trigger : 0)
                    .symbolEffect(.bounce.byLayer, options: options.nonRepeating,
                                  value: moves && meaning.behavior == .bounces ? arrivals &+ trigger : 0)
                    // A new speed restarts the rotation at it; the fan's speed moves in steps.
                    .id(rotation.map { Int(($0 * 4).rounded()) } ?? -1)
                    .transition(.opacity)
            }
        }
        .animation(motion.resolve(.forge()), value: meaning.glyph)
        .animation(motion.resolve(.forge()), value: trigger)
        .animation(motion.resolve(.forge()), value: variableValue)
        .onChange(of: meaning.moment) { old, new in
            if new != nil, new != old { arrivals &+= 1 }
        }
        .sensoryFeedback(trigger: meaning.moment) { old, new in
            haptics && new != nil && new != old ? meaning.feedback : nil
        }
        .accessibilityElement()
        .accessibilityLabel(Text(meaning.title))
        .accessibilityValue(Text(verbatim: meaning.value ?? ""))
    }

    /// Slow at a breeze, about three times faster at full speed.
    private var rotationSpeed: Double { 0.5 + (rotation ?? 0) * 1.5 }

    @ViewBuilder private var styled: some View {
        let image = meaning.glyph.image(variableValue: variableValue)
        Group {
            switch meaning.coloring {
            case .hierarchical(let color):
                image.symbolRenderingMode(.hierarchical).foregroundStyle(color)
            case .palette(let primary, let secondary):
                image.symbolRenderingMode(.palette).foregroundStyle(primary, secondary)
            case .tint:
                image.symbolRenderingMode(.monochrome).foregroundStyle(.tint)
            }
        }
        .symbolVariableValueMode(meaning.drawsValue ? .draw : .color)
    }
}

#if DEBUG
private struct LanguageTour: View {
    @State private var index = 2
    @State private var heat = 0.4
    @State private var beat = 0
    private let states = PrinterStateBadge.State.allCases

    var body: some View {
        VStack(spacing: Tokens.Spacing.xl) {
            MeaningSymbol(.printerState(states[index]), haptics: true).font(.system(.largeTitle)).imageScale(.large)
            HStack(spacing: Tokens.Spacing.l) {
                MeaningSymbol(.temperature(current: heat * 215, target: 215))
                MeaningSymbol(.fan(speed: heat))
                MeaningSymbol(.filament(color: .orange))
                MeaningSymbol(.progress(heat))
                MeaningSymbol(.create(.generate), trigger: beat)
            }
            .font(.title)
            Button("Next") {
                index = (index + 1) % states.count
                heat = heat >= 1 ? 0.1 : heat + 0.15
                beat += 1
            }
        }
    }
}

#Preview("Symbol language") { LanguageTour() }
#endif
