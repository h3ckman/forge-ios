// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// What the person chose for the app's look. A nil field means the app's own: the asset
/// catalog's AccentColor, and the device's light or dark setting.
public struct AppAppearance: Hashable, Sendable {
    public var accent: Color?
    public var colorScheme: ColorScheme?

    public init(accent: Color? = nil, colorScheme: ColorScheme? = nil) {
        self.accent = accent
        self.colorScheme = colorScheme
    }

    /// The app's own accent, in the device's light or dark.
    public static let system = AppAppearance()
}

public extension View {
    /// Applies an appearance to this view, everything it presents, and what UIKit draws for it
    /// (rule 53). It sets values and never changes the view's identity, so switching keeps every
    /// stack, scroll position and state. Wrap the change in `withAnimation`, or bind the picker
    /// with `.animation()`, so SwiftUI's colors crossfade; what UIKit draws switches at once.
    ///
    /// Apply it once, at the scene's root: it also sets the windows' tint, for what UIKit draws,
    /// and the scenes' light or dark.
    func appAppearance(_ appearance: AppAppearance) -> some View {
        modifier(AppAppearanceModifier(appearance: appearance))
    }
}

private struct AppAppearanceModifier: ViewModifier {
    let appearance: AppAppearance

    func body(content: Content) -> some View {
        content
            .tint(appearance.accent)
            #if !canImport(UIKit)
            .preferredColorScheme(appearance.colorScheme)
            #endif
            .environment(\.tintColor, appearance.accent ?? .assetAccent)
            .environment(\.accentFillColor, appearance.accent ?? .assetAccentFill)
            .onChange(of: appearance, initial: true) { _, new in WindowAppearance.apply(new) }
    }
}

/// The part of an appearance SwiftUI's environment doesn't reach: UIKit's own chrome reads the
/// window's `tintColor`, and light or dark comes from the scene's traits, for every window and
/// everything presented in it. `preferredColorScheme` isn't used beside them: a sheet that's open
/// when the choice changes keeps the old one.
enum WindowAppearance {
    @MainActor static func apply(_ appearance: AppAppearance) {
        #if canImport(UIKit)
        // A nil window tint is iOS's blue, not the asset catalog's AccentColor, so the app's own
        // accent is set by name.
        let tint = appearance.accent.map(UIColor.init) ?? UIColor(named: "AccentColor", in: .main, compatibleWith: nil)
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { window.tintColor = tint }
            if let colorScheme = appearance.colorScheme {
                scene.traitOverrides.userInterfaceStyle = colorScheme == .dark ? .dark : .light
            } else if scene.traitOverrides.contains(UITraitUserInterfaceStyle.self) {
                scene.traitOverrides.remove(UITraitUserInterfaceStyle.self)
            }
        }
        #endif
    }
}
