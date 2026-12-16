// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The kinds of generated art a hero can wear. All of it is ours, drawn in code from a seed:
/// no assets, no one else's marks.
public enum ArtCategory: String, CaseIterable, Identifiable, Hashable, Sendable, Codable {
    case printing, hardware, modeling, tabletop, patterns

    public var id: String { rawValue }

    public var name: LocalizedStringResource {
        switch self {
        case .printing: LocalizedStringResource("Printing", bundle: .module, comment: "Art category: name")
        case .hardware: LocalizedStringResource("Printer Hardware", bundle: .module, comment: "Art category: name")
        case .modeling: LocalizedStringResource("3D Modeling", bundle: .module, comment: "Art category: name")
        case .tabletop: LocalizedStringResource("Fantasy Tabletop", bundle: .module, comment: "Art category: name")
        case .patterns: LocalizedStringResource("Patterns", bundle: .module, comment: "Art category: name")
        }
    }

    /// One line on what's in it.
    public var summary: LocalizedStringResource {
        switch self {
        case .printing: LocalizedStringResource("Infill as a slicer lays it: gyroid, honeycomb, lightning and rectilinear.", bundle: .module, comment: "Art category: what's in it")
        case .hardware: LocalizedStringResource("Line art of the machines: a frame, a bed slinger, a hot end up close.", bundle: .module, comment: "Art category: what's in it")
        case .modeling: LocalizedStringResource("Wireframes and meshes: solids, low-poly terrain, a lofted surface.", bundle: .module, comment: "Art category: what's in it")
        case .tabletop: LocalizedStringResource("Dice, hex maps and rune circles, all our own.", bundle: .module, comment: "Art category: what's in it")
        case .patterns: LocalizedStringResource("Plain patterns washed in the color: waves, contours, halftone, Truchet tiles.", bundle: .module, comment: "Art category: what's in it")
        }
    }

    public var systemImage: String {
        switch self {
        case .printing: "square.stack.3d.up.fill"
        case .hardware: "printer.fill"
        case .modeling: "cube.transparent"
        case .tabletop: "die.face.5.fill"
        case .patterns: "circle.hexagongrid.fill"
        }
    }

    public var motifs: [ArtMotif] { ArtMotif.allCases.filter { $0.category == self } }
}

/// One drawing within a category.
public enum ArtMotif: String, CaseIterable, Identifiable, Hashable, Sendable, Codable {
    case gyroid, honeycomb, lightning, rectilinear
    case frame, bedSlinger, hotend
    case wireframe, terrain, surface
    case dice, hexMap, runes
    case waves, contours, halftone, truchet

    public var id: String { rawValue }

    public var category: ArtCategory {
        switch self {
        case .gyroid, .honeycomb, .lightning, .rectilinear: .printing
        case .frame, .bedSlinger, .hotend: .hardware
        case .wireframe, .terrain, .surface: .modeling
        case .dice, .hexMap, .runes: .tabletop
        case .waves, .contours, .halftone, .truchet: .patterns
        }
    }

    public var name: LocalizedStringResource {
        switch self {
        case .gyroid: LocalizedStringResource("Gyroid", bundle: .module, comment: "Art motif: name")
        case .honeycomb: LocalizedStringResource("Honeycomb", bundle: .module, comment: "Art motif: name")
        case .lightning: LocalizedStringResource("Lightning", bundle: .module, comment: "Art motif: name")
        case .rectilinear: LocalizedStringResource("Rectilinear", bundle: .module, comment: "Art motif: name")
        case .frame: LocalizedStringResource("Frame", bundle: .module, comment: "Art motif: name")
        case .bedSlinger: LocalizedStringResource("Bed Slinger", bundle: .module, comment: "Art motif: name")
        case .hotend: LocalizedStringResource("Hot End", bundle: .module, comment: "Art motif: name")
        case .wireframe: LocalizedStringResource("Wireframe", bundle: .module, comment: "Art motif: name")
        case .terrain: LocalizedStringResource("Low-Poly Terrain", bundle: .module, comment: "Art motif: name")
        case .surface: LocalizedStringResource("Lofted Surface", bundle: .module, comment: "Art motif: name")
        case .dice: LocalizedStringResource("Dice", bundle: .module, comment: "Art motif: name")
        case .hexMap: LocalizedStringResource("Hex Map", bundle: .module, comment: "Art motif: name")
        case .runes: LocalizedStringResource("Rune Circle", bundle: .module, comment: "Art motif: name")
        case .waves: LocalizedStringResource("Waves", bundle: .module, comment: "Art motif: name")
        case .contours: LocalizedStringResource("Contours", bundle: .module, comment: "Art motif: name")
        case .halftone: LocalizedStringResource("Halftone", bundle: .module, comment: "Art motif: name")
        case .truchet: LocalizedStringResource("Truchet", bundle: .module, comment: "Art motif: name")
        }
    }
}

/// Everything a piece of generated art is drawn from. The same recipe draws the same picture
/// on every device, at every size, in every version, so a printer keeps its image.
public struct ArtRecipe: Hashable, Sendable, Codable {
    public var motif: ArtMotif
    public var seed: UInt64
    public var color: IdentityColor

    public init(motif: ArtMotif, seed: UInt64, color: IdentityColor) {
        self.motif = motif
        self.seed = seed
        self.color = color
    }

    public var category: ArtCategory { motif.category }

    /// The same drawing in another color.
    public func recolored(_ color: IdentityColor) -> ArtRecipe {
        ArtRecipe(motif: motif, seed: seed, color: color)
    }

    /// The same motif and color from another seed: the next picture in the series.
    public func reseeded(_ seed: UInt64) -> ArtRecipe {
        ArtRecipe(motif: motif, seed: seed, color: color)
    }

    /// A recipe from a category, its motif picked by the seed.
    public static func from(_ category: ArtCategory, seed: UInt64, color: IdentityColor) -> ArtRecipe {
        let motifs = category.motifs
        return ArtRecipe(motif: motifs[Int(seed % UInt64(motifs.count))], seed: seed, color: color)
    }
}

/// Generated art for a hero, a card or a badge's background: drawn with `Canvas`, from a
/// recipe, with no shaders and no assets. It fills whatever frame it's given (clip it to the
/// shape it sits in) and is decorative unless given a label.
public struct GeneratedArt: View {
    private let recipe: ArtRecipe
    private let label: Text?

    /// - Parameter label: What VoiceOver reads; nil hides the art from VoiceOver, as a
    ///   decoration beside a name.
    public init(_ recipe: ArtRecipe, label: Text? = nil) {
        self.recipe = recipe
        self.label = label
    }

    public var body: some View {
        let canvas = Canvas { context, size in
            guard size.width > 1, size.height > 1 else { return }
            var painter = ArtPainter(recipe: recipe, size: size, environment: context.environment)
            painter.paint(&context)
        }
        if let label {
            canvas
                .accessibilityElement()
                .accessibilityLabel(label)
                .accessibilityAddTraits(.isImage)
        } else {
            canvas.accessibilityHidden(true)
        }
    }
}

#Preview("Every motif") {
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: Tokens.Spacing.s)], spacing: Tokens.Spacing.s) {
            ForEach(Array(ArtMotif.allCases.enumerated()), id: \.offset) { index, motif in
                GeneratedArt(ArtRecipe(motif: motif, seed: 42, color: IdentityColor.allCases[index % IdentityColor.allCases.count]))
                    .aspectRatio(1.6, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            }
        }
        .padding()
    }
}
