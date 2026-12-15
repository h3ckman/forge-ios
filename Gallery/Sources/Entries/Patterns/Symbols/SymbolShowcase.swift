// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// SwiftUI's symbol rendering modes, as the Gallery's pickers offer them. Each is Apple's own
/// modifier, unchanged.
enum SymbolLook: String, CaseIterable, Identifiable, Sendable {
    case monochrome, hierarchical, palette, multicolor, gradient

    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .monochrome: "Monochrome"
        case .hierarchical: "Hierarchical"
        case .palette: "Palette"
        case .multicolor: "Multicolor"
        case .gradient: "Gradient"
        }
    }

    var note: LocalizedStringResource {
        switch self {
        case .monochrome: "One color for every layer. Actions and generic objects (rule 36)."
        case .hierarchical: "One color, secondary layers dimmed, for depth."
        case .palette: "A color for each level: the spool's filament in its real color."
        case .multicolor: "The symbol's own colors, where color is meaning."
        case .gradient: "A gentle gradient from the one color, iOS 26 and later."
        }
    }
}

extension View {
    /// Applies a rendering mode the way an app would, with the accent for one-color modes and
    /// product colors for palette (rule 32).
    @ViewBuilder func symbolLook(_ look: SymbolLook) -> some View {
        switch look {
        case .monochrome: symbolRenderingMode(.monochrome).foregroundStyle(.tint)
        case .hierarchical: symbolRenderingMode(.hierarchical).foregroundStyle(.tint)
        case .palette:
            symbolRenderingMode(.palette)
                .foregroundStyle(.secondary, Color(Tokens.Color.Printer.heating), Color(Tokens.Color.Printer.printing))
        case .multicolor: symbolRenderingMode(.multicolor)
        case .gradient: symbolRenderingMode(.monochrome).symbolColorRenderingMode(.gradient).foregroundStyle(.tint)
        }
    }
}

/// The nine symbol weights, for pickers.
enum SymbolWeight: String, CaseIterable, Identifiable, Sendable {
    case ultraLight, thin, light, regular, medium, semibold, bold, heavy, black

    var id: String { rawValue }

    var weight: Font.Weight {
        switch self {
        case .ultraLight: .ultraLight
        case .thin: .thin
        case .light: .light
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        case .heavy: .heavy
        case .black: .black
        }
    }

    var name: LocalizedStringResource {
        switch self {
        case .ultraLight: "Ultralight"
        case .thin: "Thin"
        case .light: "Light"
        case .regular: "Regular"
        case .medium: "Medium"
        case .semibold: "Semibold"
        case .bold: "Bold"
        case .heavy: "Heavy"
        case .black: "Black"
        }
    }
}

/// The symbol scales, for pickers.
enum SymbolScale: String, CaseIterable, Identifiable, Sendable {
    case small, medium, large

    var id: String { rawValue }

    var scale: Image.Scale {
        switch self {
        case .small: .small
        case .medium: .medium
        case .large: .large
        }
    }

    var name: LocalizedStringResource {
        switch self {
        case .small: "Small"
        case .medium: "Medium"
        case .large: "Large"
        }
    }
}

/// Our symbols beside Apple's nearest ones, to judge them at the same weight and size.
enum SymbolPairs {
    static let all: [(apple: String, ours: ForgeSymbol)] = [
        ("printer", .printHead), ("flame", .hotEnd), ("doc", .gcodeFile), ("cube", .modelFile),
        ("camera.viewfinder", .scan), ("square.stack.3d.up", .layers),
    ]
}

/// A grid of our custom symbols at a weight, scale and rendering mode, each with its name.
struct CustomSymbolGrid: View {
    var symbols: [ForgeSymbol] = ForgeSymbol.domain
    var weight: Font.Weight = .regular
    var scale: Image.Scale = .medium
    var look: SymbolLook = .hierarchical
    var font: Font = .title
    var showsNames = true

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: Tokens.Size.hitTarget * 2), spacing: Tokens.Spacing.m)],
                  spacing: Tokens.Spacing.l) {
            ForEach(symbols) { symbol in
                Label {
                    Text(symbol.title).lineLimit(2)
                } icon: {
                    Image(symbol)
                        .font(font.weight(weight))
                        .imageScale(scale)
                        .symbolLook(look)
                }
                .labelStyle(.iconOnly, when: !showsNames)
                .labelStyle(.symbolCaption)
            }
        }
    }
}

extension View {
    /// Applies `style` when `condition` holds; the style nearest a label wins, so put this first.
    @ViewBuilder func labelStyle(_ style: some LabelStyle, when condition: Bool) -> some View {
        if condition { labelStyle(style) } else { self }
    }
}

/// SwiftUI's `GroupBox`, restyled as the Gallery's grouped surface: the grouped background's
/// raised color, concentric corners and the large padding. Being a group box, it stays one
/// container for VoiceOver and keeps its optional label.
struct SurfaceGroupBoxStyle: GroupBoxStyle {
    var padding: CGFloat = Tokens.Spacing.l

    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            configuration.label.font(.headline)
            configuration.content
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
    }
}

extension View {
    /// Puts this in a `GroupBox` drawn as the grouped surface. `padding` 0 for rows that pad themselves.
    func inSurface(padding: CGFloat = Tokens.Spacing.l) -> some View {
        GroupBox { self }.groupBoxStyle(SurfaceGroupBoxStyle(padding: padding))
    }
}

extension GroupBoxStyle where Self == SurfaceGroupBoxStyle {
    /// The Gallery's grouped surface.
    static var surface: SurfaceGroupBoxStyle { SurfaceGroupBoxStyle() }
    /// The grouped surface with rows running to its edges, for content that pads itself.
    static var surfaceRows: SurfaceGroupBoxStyle { SurfaceGroupBoxStyle(padding: 0) }
}

/// Whether every custom symbol loads from ForgeUI's bundle, checked when it appears.
struct SymbolLoadCheck: View {
    @State private var missing: [ForgeSymbol]?

    var body: some View {
        Group {
            if let missing {
                if missing.isEmpty {
                    Label("All \(ForgeSymbol.allCases.count) symbols load from ForgeUI's bundle", systemImage: "checkmark.seal.fill")
                        .foregroundStyle(Color(Tokens.Color.Printer.done))
                } else {
                    Label("\(missing.count) don't load: \(missing.map(\.rawValue).joined(separator: ", "))",
                          systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color(Tokens.Color.Printer.error))
                }
            } else {
                Label("Checking the bundle…", systemImage: "magnifyingglass")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.subheadline)
        .task { missing = ForgeSymbol.unavailable }
    }
}
