// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// How a printed reveal prints its subject (forge `docs/research/printed-icon.md`, "Controls").
/// One value, so the Gallery's Controls, its snapshots and a call site share it.
public struct PrintKnobs: Sendable, Equatable {
    /// What the print draws.
    public enum Technique: String, CaseIterable, Identifiable, Sendable {
        /// The subject itself, seen through the beads as they're laid: its own colors.
        case reveal
        /// Filament only, in `filament`, until the subject takes over at the end.
        case beads
        /// The beads as prisms seen from above, their top faces showing, `perspective` deep.
        case perspective
        /// The subject's outline drawn like a pen, then filled.
        case outline

        public var id: String { rawValue }

        public var name: LocalizedStringResource {
            switch self {
            case .reveal: LocalizedStringResource("Reveal", bundle: .module, comment: "Printed reveal technique: name")
            case .beads: LocalizedStringResource("Beads", bundle: .module, comment: "Printed reveal technique: name")
            case .perspective: LocalizedStringResource("Perspective", bundle: .module, comment: "Printed reveal technique: name")
            case .outline: LocalizedStringResource("Outline", bundle: .module, comment: "Printed reveal technique: name")
            }
        }
    }

    /// The order the parts print in, as a slicer would.
    public enum Order: String, CaseIterable, Identifiable, Sendable {
        /// Every part a layer at a time: the whole subject grows from the bottom.
        case byLayer
        /// Each part (a letter, a separate shape) bottom to top before the next, left to right:
        /// a slicer's sequential printing. Text reads best this way.
        case byObject

        public var id: String { rawValue }

        public var name: LocalizedStringResource {
            self == .byLayer
                ? LocalizedStringResource("By Layer", bundle: .module, comment: "Printed reveal order: name")
                : LocalizedStringResource("By Object", bundle: .module, comment: "Printed reveal order: name")
        }
    }

    /// The pace of the print over its duration. A printer moves at a constant speed, so linear
    /// looks most real; the motion tokens' curves are there to compare.
    public enum Easing: String, CaseIterable, Identifiable, Sendable {
        case linear, standard, decelerate

        public var id: String { rawValue }

        public var name: LocalizedStringResource {
            switch self {
            case .linear: LocalizedStringResource("Linear", bundle: .module, comment: "Printed reveal easing: name")
            case .standard: LocalizedStringResource("Standard", bundle: .module, comment: "Printed reveal easing: name")
            case .decelerate: LocalizedStringResource("Decelerate", bundle: .module, comment: "Printed reveal easing: name")
            }
        }

        /// The eased fraction for a fraction of the time, both 0 to 1.
        public func callAsFunction(_ fraction: Double) -> Double {
            let t = min(max(fraction, 0), 1)
            switch self {
            case .linear: return t
            case .standard: return Self.curve(Tokens.Motion.Easing.standard).value(at: t)
            case .decelerate: return Self.curve(Tokens.Motion.Easing.decelerate).value(at: t)
            }
        }

        static func curve(_ bezier: CubicBezier) -> UnitCurve {
            .bezier(startControlPoint: UnitPoint(x: bezier.x1, y: bezier.y1),
                    endControlPoint: UnitPoint(x: bezier.x2, y: bezier.y2))
        }
    }

    /// How `PrintedMark` comes to rest. Other subjects always end as themselves.
    public enum Ending: String, CaseIterable, Identifiable, Sendable {
        /// The mark's own layers, without a background: the welcome.
        case mark
        /// The mark settles onto the app icon's background tile: the App Store video, the Gallery.
        case tile

        public var id: String { rawValue }

        public var name: LocalizedStringResource {
            self == .mark
                ? LocalizedStringResource("Mark", bundle: .module, comment: "Printed reveal ending: name")
                : LocalizedStringResource("Tile", bundle: .module, comment: "Printed reveal ending: name")
        }
    }

    public var technique: Technique
    public var order: Order
    /// Seconds to print, at 1×; the motion policy's speed divides it. The finale follows.
    public var duration: Double
    /// The height of a layer, in 1024ths of the subject's longer side: 12 makes 35 layers of
    /// the icon, about 4 pt each at a 120 pt hero. Text wants about 6.
    public var layerHeight: Double
    /// The bead's height as a share of its layer; the rest is the seam between beads.
    public var lineWidth: Double
    /// The hot end riding the current point. Off for small places such as rows and buttons.
    public var showsNozzle: Bool
    /// How deep the Perspective technique's prisms are, 0 to 1.
    public var perspective: Double
    public var easing: Easing
    /// How many layers stay hot behind the nozzle, cooling as it rises.
    public var cooling: Double
    /// The newest layers' heat.
    public var hot: Color
    /// The beads' color for Beads, Perspective and Outline; Reveal keeps the subject's own colors.
    public var filament: Color
    /// A spark bursts at the end: the icon's own spark for `PrintedMark`, a small one otherwise.
    public var finale: Bool
    public var endsAs: Ending

    public init(technique: Technique = .reveal, order: Order = .byLayer,
                duration: Double = Tokens.Motion.Duration.printedReveal, layerHeight: Double = 12,
                lineWidth: Double = 0.85, showsNozzle: Bool = true, perspective: Double = 0,
                easing: Easing = .linear, cooling: Double = 6,
                hot: Color = Color(Tokens.Brand.Temperature.stop4), filament: Color = Color(Tokens.Brand.tertiary),
                finale: Bool = false, endsAs: Ending = .mark) {
        self.technique = technique
        self.order = order
        self.duration = duration
        self.layerHeight = layerHeight
        self.lineWidth = lineWidth
        self.showsNozzle = showsNozzle
        self.perspective = perspective
        self.easing = easing
        self.cooling = cooling
        self.hot = hot
        self.filament = filament
        self.finale = finale
        self.endsAs = endsAs
    }

    /// As designed, for any subject.
    public static let standard = PrintKnobs()
    /// Text and wordmarks: thinner layers, printed letter by letter.
    public static let text = PrintKnobs(order: .byObject, layerHeight: 6)
    /// The Thingforge mark: printed, then the spark strikes.
    public static let mark = PrintKnobs(finale: true)

    /// The ranges the Gallery's controls offer.
    public static let durationRange: ClosedRange<Double> = 1...5
    public static let layerHeightRange: ClosedRange<Double> = 4...32
    public static let lineWidthRange: ClosedRange<Double> = 0.5...1
    public static let coolingRange: ClosedRange<Double> = 0...12
}
