// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The short, curated set of colors a printer (later a project) can wear, the way Home's rooms
/// and Reminders' lists wear theirs. It's the thing's identity (`docs/conventions/ui.md` rules 32 and
/// 36): it tells printers apart on cards, badges, widgets and the Live Activity, and never
/// stands in for the theme's tint, its controls or its text colors. Each is one of iOS's own
/// colors, so it follows Light, Dark and Increased Contrast.
public enum IdentityColor: String, CaseIterable, Identifiable, Hashable, Sendable, Codable {
    case red, orange, yellow, green, mint, teal, blue, indigo, purple, pink, brown, graphite

    public var id: String { rawValue }

    public var name: LocalizedStringResource {
        switch self {
        case .red: LocalizedStringResource("Red", bundle: .module, comment: "Identity color: name")
        case .orange: LocalizedStringResource("Orange", bundle: .module, comment: "Identity color: name")
        case .yellow: LocalizedStringResource("Yellow", bundle: .module, comment: "Identity color: name")
        case .green: LocalizedStringResource("Green", bundle: .module, comment: "Identity color: name")
        case .mint: LocalizedStringResource("Mint", bundle: .module, comment: "Identity color: name")
        case .teal: LocalizedStringResource("Teal", bundle: .module, comment: "Identity color: name")
        case .blue: LocalizedStringResource("Blue", bundle: .module, comment: "Identity color: name")
        case .indigo: LocalizedStringResource("Indigo", bundle: .module, comment: "Identity color: name")
        case .purple: LocalizedStringResource("Purple", bundle: .module, comment: "Identity color: name")
        case .pink: LocalizedStringResource("Pink", bundle: .module, comment: "Identity color: name")
        case .brown: LocalizedStringResource("Brown", bundle: .module, comment: "Identity color: name")
        case .graphite: LocalizedStringResource("Graphite", bundle: .module, comment: "Identity color: name")
        }
    }

    public var color: Color {
        switch self {
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .mint: .mint
        case .teal: .teal
        case .blue: .blue
        case .indigo: .indigo
        case .purple: .purple
        case .pink: .pink
        case .brown: .brown
        case .graphite: .gray
        }
    }

    /// The neighbor on the color wheel that generated art blends toward, so a hero has two
    /// related tones rather than one flat hue.
    public var companion: Color {
        switch self {
        case .red: .pink
        case .orange: .red
        case .yellow: .orange
        case .green: .teal
        case .mint: .cyan
        case .teal: .blue
        case .blue: .indigo
        case .indigo: .purple
        case .purple: .indigo
        case .pink: .purple
        case .brown: .orange
        case .graphite: .gray
        }
    }

    /// Whether a white symbol on this color needs a darker fill to stay at 3:1 (rule 41).
    var needsDeeperFill: Bool { self == .yellow || self == .mint }

    /// The fill behind a white symbol: the color itself, deepened where white on it would fall
    /// under 3:1 (rule 41).
    public var symbolFill: Color {
        needsDeeperFill ? color.mix(with: .black, by: 0.22) : color
    }
}

/// A thing's own look: a color, a symbol, and a hero image, as people pick them in the
/// identity editor (Home's rooms, Reminders' lists). Everything here is optional to the person:
/// `suggested(for:)` gives every printer a look from its name, so nobody has to choose.
public struct PersonalTouch: Hashable, Sendable, Codable {
    /// What fills the hero: generated art, the person's own photo, or the color alone.
    public enum Hero: Hashable, Sendable, Codable {
        case art(ArtRecipe)
        /// The person's photo. The app keeps the image and passes it to the views that draw a
        /// hero; the touch only records that there is one.
        case photo
        case color
    }

    public var color: IdentityColor
    /// An SF Symbol's name.
    public var symbol: String
    public var hero: Hero

    public init(color: IdentityColor, symbol: String, hero: Hero) {
        self.color = color
        self.symbol = symbol
        self.hero = hero
    }

    /// A look with art for its hero, or the color alone when `art` is nil.
    public init(color: IdentityColor, symbol: String, art: ArtRecipe?) {
        self.init(color: color, symbol: symbol, hero: art.map { .art($0.recolored(color)) } ?? .color)
    }

    /// The hero's art, if it has some.
    public var art: ArtRecipe? {
        if case .art(let recipe) = hero { return recipe }
        return nil
    }

    /// The same touch in another color; its art follows the color.
    public func recolored(_ color: IdentityColor) -> PersonalTouch {
        var touch = self
        touch.color = color
        if case .art(var recipe) = hero {
            recipe.color = color
            touch.hero = .art(recipe)
        }
        return touch
    }

    /// A look picked from a name: the same name always gets the same color, symbol and art,
    /// on every device and in every version (a stable hash, never Swift's seeded `Hasher`).
    public static func suggested(for name: String) -> PersonalTouch {
        let hash = StableHash.of(name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
        let color = IdentityColor.allCases[Int(hash % UInt64(IdentityColor.allCases.count))]
        let symbols = suggestedSymbols
        let symbol = symbols[Int((hash >> 8) % UInt64(symbols.count))]
        let motifs = ArtMotif.allCases
        let motif = motifs[Int((hash >> 16) % UInt64(motifs.count))]
        return PersonalTouch(color: color, symbol: symbol,
                             hero: .art(ArtRecipe(motif: motif, seed: hash >> 24, color: color)))
    }

    /// The same touch with another symbol.
    public func withSymbol(_ symbol: String) -> PersonalTouch {
        var touch = self
        touch.symbol = symbol
        return touch
    }

    /// The same touch with another hero; art takes the touch's color.
    public func withHero(_ hero: Hero) -> PersonalTouch {
        var touch = self
        if case .art(let recipe) = hero { touch.hero = .art(recipe.recolored(color)) } else { touch.hero = hero }
        return touch
    }

    /// Words for a symbol in the grid, for VoiceOver and Large Content Viewer.
    public static func symbolName(_ symbol: String) -> LocalizedStringResource {
        switch symbol {
        case "printer.fill": LocalizedStringResource("Printer", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "cube.fill": LocalizedStringResource("Cube", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "hammer.fill": LocalizedStringResource("Hammer", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "wrench.and.screwdriver.fill": LocalizedStringResource("Tools", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "gearshape.fill": LocalizedStringResource("Gear", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "cpu.fill": LocalizedStringResource("Chip", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "fan.fill": LocalizedStringResource("Fan", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "bolt.fill": LocalizedStringResource("Bolt", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "flame.fill": LocalizedStringResource("Flame", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "drop.fill": LocalizedStringResource("Drop", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "snowflake": LocalizedStringResource("Snowflake", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "sparkles": LocalizedStringResource("Sparkles", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "star.fill": LocalizedStringResource("Star", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "heart.fill": LocalizedStringResource("Heart", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "crown.fill": LocalizedStringResource("Crown", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "shield.fill": LocalizedStringResource("Shield", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "flag.fill": LocalizedStringResource("Flag", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "trophy.fill": LocalizedStringResource("Trophy", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "die.face.5.fill": LocalizedStringResource("Die", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "puzzlepiece.fill": LocalizedStringResource("Puzzle Piece", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "gamecontroller.fill": LocalizedStringResource("Game Controller", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "theatermasks.fill": LocalizedStringResource("Masks", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "paintpalette.fill": LocalizedStringResource("Palette", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "pencil.and.ruler.fill": LocalizedStringResource("Pencil and Ruler", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "leaf.fill": LocalizedStringResource("Leaf", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "tree.fill": LocalizedStringResource("Tree", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "mountain.2.fill": LocalizedStringResource("Mountains", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "pawprint.fill": LocalizedStringResource("Paw Print", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "tortoise.fill": LocalizedStringResource("Tortoise", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "hare.fill": LocalizedStringResource("Hare", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "bird.fill": LocalizedStringResource("Bird", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "fish.fill": LocalizedStringResource("Fish", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "ladybug.fill": LocalizedStringResource("Ladybug", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "moon.fill": LocalizedStringResource("Moon", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "sun.max.fill": LocalizedStringResource("Sun", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        case "house.fill": LocalizedStringResource("House", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        default: LocalizedStringResource("Symbol", bundle: .module, comment: "Personal touch symbol: name for VoiceOver")
        }
    }

    /// The symbols a name can pick: the printing-flavored part of the grid.
    private static let suggestedSymbols = [
        "printer.fill", "cube.fill", "hammer.fill", "wrench.and.screwdriver.fill", "gearshape.fill", "bolt.fill",
        "flame.fill", "sparkles", "star.fill", "shield.fill", "flag.fill", "leaf.fill",
    ]

    /// The symbol grid, in rows of six: making, making it go, play, nature, places.
    public static let symbols = [
        "printer.fill", "cube.fill", "hammer.fill", "wrench.and.screwdriver.fill", "gearshape.fill", "cpu.fill",
        "fan.fill", "bolt.fill", "flame.fill", "drop.fill", "snowflake", "sparkles",
        "star.fill", "heart.fill", "crown.fill", "shield.fill", "flag.fill", "trophy.fill",
        "die.face.5.fill", "puzzlepiece.fill", "gamecontroller.fill", "theatermasks.fill", "paintpalette.fill", "pencil.and.ruler.fill",
        "leaf.fill", "tree.fill", "mountain.2.fill", "pawprint.fill", "tortoise.fill", "hare.fill",
        "bird.fill", "fish.fill", "ladybug.fill", "moon.fill", "sun.max.fill", "house.fill",
    ]
}

public extension PersonalTouch {
    /// A complete look to start from.
    struct Preset: Identifiable, Hashable, Sendable {
        public let id: String
        public let name: LocalizedStringResource
        public let touch: PersonalTouch

        public init(id: String, name: LocalizedStringResource, touch: PersonalTouch) {
            self.id = id
            self.name = name
            self.touch = touch
        }

        public static func == (a: Preset, b: Preset) -> Bool { a.id == b.id }
        public func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    /// A few complete looks, one per art category and a plain one.
    static let presets: [Preset] = [
        Preset(id: "workshop", name: LocalizedStringResource("Workshop", bundle: .module, comment: "Personal touch preset: name"),
               touch: PersonalTouch(color: .orange, symbol: "hammer.fill",
                                    hero: .art(ArtRecipe(motif: .bedSlinger, seed: 7, color: .orange)))),
        Preset(id: "lab", name: LocalizedStringResource("Lab", bundle: .module, comment: "Personal touch preset: name"),
               touch: PersonalTouch(color: .teal, symbol: "drop.fill",
                                    hero: .art(ArtRecipe(motif: .gyroid, seed: 11, color: .teal)))),
        Preset(id: "studio", name: LocalizedStringResource("Studio", bundle: .module, comment: "Personal touch preset: name"),
               touch: PersonalTouch(color: .indigo, symbol: "cube.fill",
                                    hero: .art(ArtRecipe(motif: .wireframe, seed: 3, color: .indigo)))),
        Preset(id: "dungeon", name: LocalizedStringResource("Dungeon", bundle: .module, comment: "Personal touch preset: name"),
               touch: PersonalTouch(color: .purple, symbol: "die.face.5.fill",
                                    hero: .art(ArtRecipe(motif: .runes, seed: 13, color: .purple)))),
        Preset(id: "garden", name: LocalizedStringResource("Garden", bundle: .module, comment: "Personal touch preset: name"),
               touch: PersonalTouch(color: .green, symbol: "leaf.fill",
                                    hero: .art(ArtRecipe(motif: .contours, seed: 5, color: .green)))),
        Preset(id: "forge", name: LocalizedStringResource("Forge", bundle: .module, comment: "Personal touch preset: name"),
               touch: PersonalTouch(color: .red, symbol: "flame.fill",
                                    hero: .art(ArtRecipe(motif: .lightning, seed: 21, color: .red)))),
        Preset(id: "plain", name: LocalizedStringResource("Plain", bundle: .module, comment: "Personal touch preset: name"),
               touch: PersonalTouch(color: .graphite, symbol: "printer.fill", hero: .color)),
    ]
}

/// FNV-1a over UTF-8: the same string gives the same number on every device and launch.
enum StableHash {
    static func of(_ string: String) -> UInt64 {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01B3
        }
        // FNV's low bits mix poorly for short strings; one round of SplitMix's finalizer spreads them.
        hash = (hash ^ (hash >> 30)) &* 0xBF58_476D_1CE4_E5B9
        hash = (hash ^ (hash >> 27)) &* 0x94D0_49BB_1331_11EB
        return hash ^ (hash >> 31)
    }
}
