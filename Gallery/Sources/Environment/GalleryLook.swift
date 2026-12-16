// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// The Gallery's comparison of the look, inside the Gallery only (Alex, 2026-12-15: "go
/// native"). Thingforge itself has no theme object: ember is the app's AccentColor in its asset
/// catalog, iOS's own colors and type do the rest, and product colors come straight from
/// ForgeTokens. The Gallery's AccentColor is the same ember, so the Thingforge theme is exactly
/// the app; System draws iOS's own blue as the tint, to see each control as iOS draws it.
struct GalleryLook: Hashable, Sendable {
    var theme: GallerySettings.Theme

    static let app = GalleryLook(theme: .thingforge)

    /// The tint to set over the app's own: nil when the look is the app's (the asset catalog's
    /// AccentColor reaches everything by itself), iOS's blue for System.
    var tint: Color? {
        switch theme {
        case .system: Color(uiColor: .systemBlue)
        case .thingforge: nil
        }
    }

    /// A short key for picture caches.
    var key: String { theme.rawValue }
}

extension EnvironmentValues {
    /// The look the Gallery is drawing in, for pictures and pages that show it.
    @Entry var galleryLook: GalleryLook = .app
}

extension View {
    /// Draws the content in a look: nothing over the app's own when it's the app's; otherwise
    /// its tint.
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
