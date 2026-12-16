// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Thingforge's symbol language: each meaning gets one symbol and one behavior, used
/// everywhere (forge `docs/plans/ui-overhaul/00-phase-0.md`, "Symbols: Apple's, and ours"). A
/// meaning says which symbol, how it's colored, how it moves, its Reduce Motion version and
/// its haptic; `MeaningSymbol` draws it.
///
/// ```swift
/// MeaningSymbol(.printerState(printer.state), haptics: true)
/// MeaningSymbol(.temperature(current: nozzle, target: 215))
/// MeaningSymbol(.fan(speed: 0.6))
/// MeaningSymbol(.filament(color: spool.color))
/// MeaningSymbol(.progress(0.42))
/// MeaningSymbol(.create(.generate), trigger: uses)
/// ```
public struct SymbolMeaning: Sendable, Equatable {
    /// The symbol: Apple's by name, or one of ours.
    public enum Glyph: Sendable, Hashable {
        case system(String)
        case forge(ForgeSymbol)

        /// The symbol's name, as code uses it.
        public var name: String {
            switch self {
            case .system(let name): name
            case .forge(let symbol): symbol.rawValue
            }
        }

        /// The image, with a variable value where the meaning has one.
        public func image(variableValue: Double? = nil) -> Image {
            switch self {
            case .system(let name): Image(systemName: name, variableValue: variableValue)
            case .forge(let symbol): Image(symbol, variableValue: variableValue)
            }
        }
    }

    /// How the symbol moves. Each has a Reduce Motion version (rule 39): nothing moves on its
    /// own, a new symbol fades in, and values land at once.
    public enum Behavior: Sendable, Equatable {
        /// Holds still.
        case still
        /// Glows, pulsing in opacity, for as long as it lasts (heating). Apple's `flame` has no
        /// variable-color layers to light in turn, so it pulses as a whole.
        case pulsing
        /// Breathes, for as long as it lasts (printing).
        case breathing
        /// Replaces the symbol before it (paused).
        case replacing
        /// Draws itself on when it arrives (done).
        case drawnOn
        /// Wiggles once when it arrives (an error).
        case wigglesOnce
        /// Turns continuously, faster with `speed` (0…1); still at 0 (the fan).
        case rotating(speed: Double)
        /// Shows a value from 0 to 1 as variable color (a temperature, a print's progress).
        case value(Double)
        /// Bounces when it's used or its value changes (Create's tools, a filament swap).
        case bounces
    }

    /// How it's colored: product colors for what a thing is, the accent for what you do (rule 36).
    public enum Coloring: Sendable, Equatable {
        /// One color, with the secondary layers dimmed.
        case hierarchical(Color)
        /// Two colors: the primary level, then the secondary one.
        case palette(Color, Color)
        /// Flat in the accent, for actions.
        case tint
    }

    public var glyph: Glyph
    public var behavior: Behavior
    public var coloring: Coloring
    /// The haptic that marks arriving at this meaning, when `MeaningSymbol` has haptics on.
    public var feedback: SensoryFeedback?
    /// Changes exactly when something happens that the haptic marks; nil when nothing does.
    public var moment: String?
    /// What it means, for VoiceOver and captions.
    public var title: String
    /// Its value in words, for VoiceOver ("72% of target").
    public var value: String?
    /// Draws a `.value` along the symbol's draw paths (`.symbolVariableValueMode(.draw)`) instead
    /// of lighting its layers: for symbols that carry draw data, like `thermometer.medium`.
    public var drawsValue: Bool

    public init(glyph: Glyph, behavior: Behavior, coloring: Coloring, feedback: SensoryFeedback? = nil,
                moment: String? = nil, title: String, value: String? = nil, drawsValue: Bool = false) {
        self.drawsValue = drawsValue
        self.glyph = glyph
        self.behavior = behavior
        self.coloring = coloring
        self.feedback = feedback
        self.moment = moment
        self.title = title
        self.value = value
    }

    public static func == (a: SymbolMeaning, b: SymbolMeaning) -> Bool {
        a.glyph == b.glyph && a.behavior == b.behavior && a.coloring == b.coloring && a.moment == b.moment
            && a.title == b.title && a.value == b.value && a.drawsValue == b.drawsValue
    }
}

// MARK: - The language

public extension SymbolMeaning {
    /// A printer's state: idle still, heating `flame` glowing (pulse), printing `printer`
    /// breathing, paused replaced by `pause`, done `checkmark.circle` drawn on, an error
    /// `exclamationmark.triangle` wiggling once. Each in its printer color token, and each
    /// with its own symbol, so color is never the only cue (rule 42): printing is the filled
    /// printer, idle the outline. Each symbol is one that can play its effect: done is the
    /// circled check because the plain one has no draw paths.
    static func printerState(_ state: PrinterStateBadge.State) -> SymbolMeaning {
        let glyph: String
        let behavior: Behavior
        let feedback: SensoryFeedback?
        switch state {
        case .offline: (glyph, behavior, feedback) = ("wifi.slash", .still, nil)
        case .idle: (glyph, behavior, feedback) = ("printer", .still, nil)
        case .heating: (glyph, behavior, feedback) = ("flame", .pulsing, .impact(flexibility: .soft, intensity: 0.6))
        case .printing: (glyph, behavior, feedback) = ("printer.fill", .breathing, .impact(flexibility: .soft, intensity: 0.6))
        case .paused: (glyph, behavior, feedback) = ("pause", .replacing, .impact(weight: .medium))
        case .done: (glyph, behavior, feedback) = ("checkmark.circle", .drawnOn, .success)
        case .error: (glyph, behavior, feedback) = ("exclamationmark.triangle", .wigglesOnce, .error)
        }
        return SymbolMeaning(glyph: .system(glyph), behavior: behavior, coloring: .hierarchical(Color(state.color)),
                             feedback: feedback, moment: state.rawValue, title: state.title)
    }

    /// A temperature: `thermometer.medium`, its mercury drawn to current ÷ target, in the heat
    /// scale's color (`thermometer.variable` ignores its value; the medium one carries draw
    /// paths). A level-change haptic when it reaches its target.
    static func temperature(current: Double, target: Double) -> SymbolMeaning {
        let fraction = target > 0 ? min(max(current / target, 0), 1) : 0
        let reached = target > 0 && fraction >= 0.98
        return SymbolMeaning(
            glyph: .system("thermometer.medium"), behavior: .value(fraction), coloring: .hierarchical(HeatScale.color(at: fraction)),
            feedback: .levelChange, moment: reached ? "reached" : nil,
            title: String(localized: "Temperature", bundle: .module, comment: "Symbol language: a temperature"),
            value: target > 0
                ? String(localized: "\(fraction.formatted(.percent.precision(.fractionLength(0)))) of target", bundle: .module,
                         comment: "Symbol language: a temperature as a share of its target, VoiceOver")
                : String(localized: "Off", bundle: .module, comment: "Symbol language: a heater with no target, VoiceOver"),
            drawsValue: true)
    }

    /// The fan: `fan`, turning faster with its speed (0…1), still when it's off.
    static func fan(speed: Double) -> SymbolMeaning {
        let speed = min(max(speed, 0), 1)
        return SymbolMeaning(
            glyph: .system("fan"), behavior: .rotating(speed: speed), coloring: .hierarchical(.secondary),
            title: String(localized: "Fan", bundle: .module, comment: "Symbol language: the part-cooling fan"),
            value: speed > 0 ? speed.formatted(.percent.precision(.fractionLength(0)))
                : String(localized: "Off", bundle: .module, comment: "Symbol language: the fan is off, VoiceOver"))
    }

    /// Filament: our spool in palette mode, its filament in the filament's real color. It
    /// bounces, with a selection tick, when the filament changes.
    static func filament(color: Color, name: String? = nil) -> SymbolMeaning {
        SymbolMeaning(
            glyph: .forge(.spool), behavior: .bounces, coloring: .palette(.secondary, color),
            feedback: .selection, moment: name ?? color.description,
            title: String(localized: "Filament", bundle: .module, comment: "Symbol language: the loaded filament"),
            value: name)
    }

    /// A print's progress: our layers symbol, its layers lighting from the bottom up as the
    /// print grows.
    static func progress(_ fraction: Double) -> SymbolMeaning {
        let fraction = min(max(fraction, 0), 1)
        return SymbolMeaning(
            glyph: .forge(.layers), behavior: .value(fraction), coloring: .hierarchical(Color(Tokens.Color.Job.inProgress)),
            title: String(localized: "Progress", bundle: .module, comment: "Symbol language: a print's progress"),
            value: fraction.formatted(.percent.precision(.fractionLength(0))))
    }

    /// Create's tools: flat in the accent, since they're things you do (rule 36), bouncing
    /// when used.
    static func create(_ tool: CreateTool) -> SymbolMeaning {
        SymbolMeaning(glyph: .system(tool.systemImage), behavior: .bounces, coloring: .tint, title: tool.title)
    }

    /// Create's tools, each with one symbol.
    enum CreateTool: String, CaseIterable, Identifiable, Sendable {
        case ai, measure, level, scan, generate

        public var id: String { rawValue }

        public var systemImage: String {
            switch self {
            case .ai: "sparkles"
            case .measure: "ruler"
            case .level: "level"
            case .scan: "camera.viewfinder"
            case .generate: "wand.and.stars"
            }
        }

        public var title: String {
            switch self {
            case .ai: String(localized: "AI", bundle: .module, comment: "Create tool: AI suggestions")
            case .measure: String(localized: "Measure", bundle: .module, comment: "Create tool: measure with the camera")
            case .level: String(localized: "Level", bundle: .module, comment: "Create tool: check a surface is level")
            case .scan: String(localized: "Scan", bundle: .module, comment: "Create tool: scan an object")
            case .generate: String(localized: "Generate", bundle: .module, comment: "Create tool: generate a part")
            }
        }
    }
}

// MARK: - Describing it

public extension SymbolMeaning.Behavior {
    /// How it moves, in words, for the Gallery and docs.
    var motionDescription: String {
        switch self {
        case .still: String(localized: "Still", bundle: .module, comment: "Symbol behavior")
        case .pulsing: String(localized: "Glows (pulse)", bundle: .module, comment: "Symbol behavior")
        case .breathing: String(localized: "Breathes", bundle: .module, comment: "Symbol behavior")
        case .replacing: String(localized: "Replaces the symbol before it", bundle: .module, comment: "Symbol behavior")
        case .drawnOn: String(localized: "Draws on", bundle: .module, comment: "Symbol behavior")
        case .wigglesOnce: String(localized: "Wiggles once", bundle: .module, comment: "Symbol behavior")
        case .rotating: String(localized: "Turns with its speed", bundle: .module, comment: "Symbol behavior")
        case .value: String(localized: "Variable value", bundle: .module, comment: "Symbol behavior")
        case .bounces: String(localized: "Bounces when used", bundle: .module, comment: "Symbol behavior")
        }
    }

    /// Its Reduce Motion version, in words (rule 39).
    var reducedDescription: String {
        switch self {
        case .still, .rotating, .breathing, .pulsing, .bounces, .wigglesOnce:
            String(localized: "Holds still", bundle: .module, comment: "Symbol behavior with Reduce Motion")
        case .replacing, .drawnOn:
            String(localized: "Fades in", bundle: .module, comment: "Symbol behavior with Reduce Motion")
        case .value:
            String(localized: "The value lands at once", bundle: .module, comment: "Symbol behavior with Reduce Motion")
        }
    }
}
