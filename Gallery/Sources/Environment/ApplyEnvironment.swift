// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

extension View {
    /// Applies the Gallery's environment switches to this view and everything it presents.
    func galleryEnvironment(_ settings: GallerySettings) -> some View {
        modifier(ApplyEnvironment(settings: settings))
    }
}

private struct ApplyEnvironment: ViewModifier {
    let settings: GallerySettings

    func body(content: Content) -> some View {
        content
            .preferredColorScheme(settings.appearance.colorScheme)
            .forgeTheme(settings.theme.kind, complexion: settings.complexion)
            .environment(\.tintColor, settings.tint ?? .accentColor)
            .motionPolicy(speed: settings.motionSpeed, reduced: settings.motionReduced)
            .environment(\.sampleLanguage, settings.language)
            .environment(\.stageWidth, settings.stageWidth)
            .environment(\.sampleConditions, settings.sampleConditions)
            .modifier(OptionalEnvironment(textSize: settings.textSize, direction: settings.layoutDirection,
                                          locale: settings.region.locale))
            .colorVision(settings.colorVision)
            .onChange(of: TraitKey(settings), initial: true) { _, key in key.apply() }
    }
}

/// SwiftUI's own values, set only when a switch overrides the device.
private struct OptionalEnvironment: ViewModifier {
    let textSize: DynamicTypeSize?
    let direction: LayoutDirection?
    /// The Region formats switch: numbers, dates and times, never the Gallery's words.
    let locale: Locale?

    func body(content: Content) -> some View {
        content
            .transformEnvironment(\.dynamicTypeSize) { if let textSize { $0 = textSize } }
            .transformEnvironment(\.layoutDirection) { if let direction { $0 = direction } }
            .transformEnvironment(\.locale) { if let locale { $0 = locale } }
    }
}

/// The switches SwiftUI can't set from a view: Increased Contrast, and the text size and
/// direction of what UIKit draws (tab bars, navigation bars, alerts). They go on the window
/// scenes' trait overrides, which every window and presentation in the app inherits.
private struct TraitKey: Equatable {
    let contrast: GallerySettings.Contrast
    let textSize: DynamicTypeSize?
    let direction: LayoutDirection?
    let colorScheme: ColorScheme?
    /// The theme's tint for what UIKit presents (popovers, alerts, the share sheet); nil is iOS's own.
    let tint: Color?

    @MainActor init(_ settings: GallerySettings) {
        contrast = settings.contrast
        textSize = settings.textSize
        direction = settings.layoutDirection
        colorScheme = settings.appearance.colorScheme
        tint = settings.tint
    }

    @MainActor func apply() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { window.tintColor = tint.map(UIColor.init) }
            switch contrast {
            case .device: if scene.traitOverrides.contains(UITraitAccessibilityContrast.self) { scene.traitOverrides.remove(UITraitAccessibilityContrast.self) }
            case .standard: scene.traitOverrides.accessibilityContrast = .normal
            case .increased: scene.traitOverrides.accessibilityContrast = .high
            }
            if let textSize {
                scene.traitOverrides.preferredContentSizeCategory = UIContentSizeCategory(textSize)
            } else if scene.traitOverrides.contains(UITraitPreferredContentSizeCategory.self) {
                scene.traitOverrides.remove(UITraitPreferredContentSizeCategory.self)
            }
            if let direction {
                scene.traitOverrides.layoutDirection = direction == .rightToLeft ? .rightToLeft : .leftToRight
            } else if scene.traitOverrides.contains(UITraitLayoutDirection.self) {
                scene.traitOverrides.remove(UITraitLayoutDirection.self)
            }
            if let colorScheme {
                scene.traitOverrides.userInterfaceStyle = colorScheme == .dark ? .dark : .light
            } else if scene.traitOverrides.contains(UITraitUserInterfaceStyle.self) {
                scene.traitOverrides.remove(UITraitUserInterfaceStyle.self)
            }
        }
    }
}
