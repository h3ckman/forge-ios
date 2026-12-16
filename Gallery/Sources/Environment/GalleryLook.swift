// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// The Gallery's comparison tools for the look, inside the Gallery only (Alex, 2026-12-15: "go
/// native"). Thingforge itself has no theme object: ember is the app's AccentColor in its asset
/// catalog, iOS's own colors do the rest, and product colors come straight from ForgeTokens.
/// The Gallery's AccentColor is the same ember, so Thingforge with Ember is exactly the app.
///
/// To compare, the Gallery can draw:
/// - **System:** iOS's own blue as the tint, to see each control as iOS draws it;
/// - **a complexion candidate:** a tint, type and density to try. Alex picks one at checkpoint
///   0b; its values then become plain tokens in forge, and the candidates are deleted.
struct GalleryLook: Hashable, Sendable {
    var theme: GallerySettings.Theme
    var complexion: Complexion

    static let app = GalleryLook(theme: .thingforge, complexion: .ember)

    /// The tint to set over the app's own: nil when the look is the app's (the asset catalog's
    /// AccentColor reaches everything by itself), iOS's blue for System, the candidate's otherwise.
    var tint: Color? {
        switch theme {
        case .system: Color(uiColor: .systemBlue)
        case .thingforge: complexion.accent
        }
    }

    /// A short key for picture caches.
    var key: String { "\(theme.rawValue).\(complexion.id)" }
}

/// A complexion candidate: a tint, type overrides per text role, and a density. Gallery-only.
struct Complexion: Hashable, Sendable, Identifiable {
    enum Density: String, CaseIterable, Identifiable, Sendable {
        case compact, regular, roomy
        var id: String { rawValue }
        /// The space a preview card puts between its parts.
        var gap: Double {
            switch self {
            case .compact: Tokens.Spacing.xs
            case .regular: Tokens.Spacing.s
            case .roomy: Tokens.Spacing.m
            }
        }

        var name: LocalizedStringResource {
            switch self {
            case .compact: "Compact"
            case .regular: "Regular"
            case .roomy: "Roomy"
            }
        }
    }

    let id: String
    let name: LocalizedStringResource
    let summary: LocalizedStringResource
    /// nil is the app's AccentColor.
    let accent: Color?
    let density: Density
    let type: [TextRole: TextOverride]

    static func == (a: Complexion, b: Complexion) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }

    /// The icon's ember on iOS's type as designed: the app as it is.
    static let ember = Complexion(
        id: "ember", name: "Ember", summary: "The icon's orange on iOS's own type. The app as it is.",
        accent: nil, density: .regular, type: [:])

    /// An instrument panel: steel blue, wide semibold headings, monospaced numbers, compact rows.
    static let steel = Complexion(
        id: "steel", name: "Steel", summary: "An instrument panel: steel blue, wide headings, monospaced numbers, compact rows.",
        accent: candidate(light: 0x2F6FA8, dark: 0x5AA2E6, lightContrast: 0x1D5482, darkContrast: 0x86BDF0),
        density: .compact,
        type: [.title: TextOverride(weight: .semibold, width: .expanded),
               .header: TextOverride(weight: .semibold, width: .expanded),
               .number: TextOverride(design: .monospaced)])

    /// A maker's bench: warm bronze, rounded type throughout with heavy titles, roomy spacing.
    static let bronze = Complexion(
        id: "bronze", name: "Bronze", summary: "A maker's bench: warm bronze, rounded type, heavy titles, room to breathe.",
        accent: candidate(light: 0xB0602F, dark: 0xE0915C, lightContrast: 0x8A4520, darkContrast: 0xF0AD80),
        density: .roomy,
        type: [.title: TextOverride(weight: .heavy, design: .rounded),
               .header: TextOverride(weight: .bold, design: .rounded),
               .body: TextOverride(design: .rounded),
               .caption: TextOverride(design: .rounded),
               .button: TextOverride(weight: .semibold, design: .rounded),
               .number: TextOverride(weight: .semibold, design: .rounded)])

    static let all: [Complexion] = [.ember, .steel, .bronze]

    static func named(_ id: String) -> Complexion? { all.first { $0.id == id } }

    /// A candidate's tint in each appearance. These values are on trial in the Gallery only and
    /// are deleted when one is chosen; the winner's become tokens in forge.
    private static func candidate(light: UInt32, dark: UInt32, lightContrast: UInt32, darkContrast: UInt32) -> Color {
        func color(_ hex: UInt32) -> UIColor {
            UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
        return Color(uiColor: UIColor { traits in
            let contrast = traits.accessibilityContrast == .high
            return traits.userInterfaceStyle == .dark ? color(contrast ? darkContrast : dark)
                                                      : color(contrast ? lightContrast : light)
        })
    }
}

extension EnvironmentValues {
    /// The look the Gallery is drawing in, for pictures and pages that show it.
    @Entry var galleryLook: GalleryLook = .app
}

extension View {
    /// Draws the content in a look: nothing over the app's own when it's the app's; otherwise
    /// the tint, the candidate's type overrides, and its density through iOS's own list and
    /// control sizes.
    func galleryLook(_ look: GalleryLook) -> some View {
        modifier(GalleryLookModifier(look: look))
    }
}

private struct GalleryLookModifier: ViewModifier {
    let look: GalleryLook

    func body(content: Content) -> some View {
        content
            .modifier(TintOverride(tint: look.tint))
            .environment(\.galleryLook, look)
            .listSectionSpacing(look.complexion.density == .compact ? .compact : .default)
            .listRowSpacing(look.complexion.density == .roomy ? Tokens.Spacing.xs : nil)
            .controlSize(look.complexion.density == .compact ? .small : look.complexion.density == .roomy ? .large : .regular)
            .textOverrides(look.complexion.type)
    }
}

/// A tint over the app's AccentColor, for comparisons. It also tints switches, which the app's
/// own accent color leaves green; that's accepted in the comparisons.
private struct TintOverride: ViewModifier {
    let tint: Color?

    func body(content: Content) -> some View {
        if let tint { content.tint(tint) } else { content }
    }
}
