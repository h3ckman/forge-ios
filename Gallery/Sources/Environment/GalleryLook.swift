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
    private static let systemTint = Color(uiColor: .systemBlue)

    /// The accent over the app's own: nil when the look is the app's (the asset catalog's
    /// AccentColor reaches everything by itself), iOS's blue for System. A chosen accent tints
    /// switches too, as `.tint(_:)` does in iOS (rule 30).
    var tint: Color? {
        switch theme {
        case .system: Self.systemTint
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
    /// Draws a stage or a picture in a look, as values only (rule 53), so a side-by-side
    /// comparison or a cached picture never touches the window. The app's root uses
    /// `.appAppearance(_:)` instead. A nil tint belongs at a picture's root (rule 53); on a
    /// stage inside a tinted view what it does isn't documented, which is why the Appearance
    /// entry can't show Thingforge's accent under Tune's System theme.
    func galleryLook(_ look: GalleryLook) -> some View {
        tint(look.tint)
            .environment(\.tintColor, look.tint ?? .assetAccent)
            .environment(\.accentFillColor, look.tint ?? .assetAccentFill)
            .environment(\.galleryLook, look)
    }
}
