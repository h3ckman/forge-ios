// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The short, curated set of colors a printer (later a project) can wear, the way Home's rooms
/// and Reminders' lists wear theirs. It's the thing's identity (`docs/ui-rules.md` rules 32 and
/// 36): it tells printers apart on cards, badges, widgets and the Live Activity, and never
/// stands in for the theme's tint, its controls or its text colors. Each is one of iOS's own
/// colors, so it follows Light, Dark and Increased Contrast.
public enum IdentityColor: String, CaseIterable, Identifiable, Hashable, Sendable, Codable {
    case red, orange, yellow, green, mint, teal, blue, indigo, purple, pink, brown, graphite

    public var id: String { rawValue }

    public var name: LocalizedStringResource {
        switch self {
        case .red: "Red"
        case .orange: "Orange"
        case .yellow: "Yellow"
        case .green: "Green"
        case .mint: "Mint"
        case .teal: "Teal"
        case .blue: "Blue"
        case .indigo: "Indigo"
        case .purple: "Purple"
        case .pink: "Pink"
        case .brown: "Brown"
        case .graphite: "Graphite"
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
        case "printer.fill": "Printer"
        case "cube.fill": "Cube"
        case "hammer.fill": "Hammer"
        case "wrench.and.screwdriver.fill": "Tools"
        case "gearshape.fill": "Gear"
        case "cpu.fill": "Chip"
        case "fan.fill": "Fan"
        case "bolt.fill": "Bolt"
        case "flame.fill": "Flame"
        case "drop.fill": "Drop"
        case "snowflake": "Snowflake"
        case "sparkles": "Sparkles"
        case "star.fill": "Star"
        case "heart.fill": "Heart"
        case "crown.fill": "Crown"
        case "shield.fill": "Shield"
        case "flag.fill": "Flag"
        case "trophy.fill": "Trophy"
        case "die.face.5.fill": "Die"
        case "puzzlepiece.fill": "Puzzle Piece"
        case "gamecontroller.fill": "Game Controller"
        case "theatermasks.fill": "Masks"
        case "paintpalette.fill": "Palette"
        case "pencil.and.ruler.fill": "Pencil and Ruler"
        case "leaf.fill": "Leaf"
        case "tree.fill": "Tree"
        case "mountain.2.fill": "Mountains"
        case "pawprint.fill": "Paw Print"
        case "tortoise.fill": "Tortoise"
        case "hare.fill": "Hare"
        case "bird.fill": "Bird"
        case "fish.fill": "Fish"
        case "ladybug.fill": "Ladybug"
        case "moon.fill": "Moon"
        case "sun.max.fill": "Sun"
        case "house.fill": "House"
        default: "Symbol"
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
        Preset(id: "workshop", name: "Workshop",
               touch: PersonalTouch(color: .orange, symbol: "hammer.fill",
                                    hero: .art(ArtRecipe(motif: .bedSlinger, seed: 7, color: .orange)))),
        Preset(id: "lab", name: "Lab",
               touch: PersonalTouch(color: .teal, symbol: "drop.fill",
                                    hero: .art(ArtRecipe(motif: .gyroid, seed: 11, color: .teal)))),
        Preset(id: "studio", name: "Studio",
               touch: PersonalTouch(color: .indigo, symbol: "cube.fill",
                                    hero: .art(ArtRecipe(motif: .wireframe, seed: 3, color: .indigo)))),
        Preset(id: "dungeon", name: "Dungeon",
               touch: PersonalTouch(color: .purple, symbol: "die.face.5.fill",
                                    hero: .art(ArtRecipe(motif: .runes, seed: 13, color: .purple)))),
        Preset(id: "garden", name: "Garden",
               touch: PersonalTouch(color: .green, symbol: "leaf.fill",
                                    hero: .art(ArtRecipe(motif: .contours, seed: 5, color: .green)))),
        Preset(id: "forge", name: "Forge",
               touch: PersonalTouch(color: .red, symbol: "flame.fill",
                                    hero: .art(ArtRecipe(motif: .lightning, seed: 21, color: .red)))),
        Preset(id: "plain", name: "Plain",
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
