// SPDX-License-Identifier: AGPL-3.0-only
@_exported import ForgeTokens
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// Design tokens in SwiftUI. Dimensions and durations are plain numbers and go straight in
// (`.padding(Tokens.Spacing.l)`); colors are shape styles that follow the appearance
// (`.foregroundStyle(Tokens.Color.Printer.heating)`); `Font.forge` and `Animation.forge`
// map type roles and motion.

extension TokenColor: @retroactive ShapeStyle {
    public func resolve(in environment: EnvironmentValues) -> Color { Color(self) }
}

extension AdaptiveColor: @retroactive ShapeStyle {
    public func resolve(in environment: EnvironmentValues) -> Color {
        Color(resolved(dark: environment.colorScheme == .dark, increasedContrast: environment.colorSchemeContrast == .increased))
    }
}

public extension Color {
    /// A fixed color.
    init(_ token: TokenColor) {
        self.init(.sRGB, red: token.red, green: token.green, blue: token.blue, opacity: token.opacity)
    }

    /// A color that follows light, dark, and increased contrast by itself, for APIs that
    /// need a `Color` rather than a shape style (`tint`, `Canvas`, gradients).
    init(_ adaptive: AdaptiveColor) {
        #if canImport(UIKit)
        self.init(uiColor: UIColor { traits in
            UIColor(Color(adaptive.resolved(dark: traits.userInterfaceStyle == .dark,
                                            increasedContrast: traits.accessibilityContrast == .high)))
        })
        #elseif canImport(AppKit)
        self.init(nsColor: NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [.aqua, .darkAqua, .accessibilityHighContrastAqua,
                                                    .accessibilityHighContrastDarkAqua])
            let dark = match == .darkAqua || match == .accessibilityHighContrastDarkAqua
            let contrast = match == .accessibilityHighContrastAqua || match == .accessibilityHighContrastDarkAqua
            return NSColor(Color(adaptive.resolved(dark: dark, increasedContrast: contrast)))
        })
        #endif
    }
}

public extension Font {
    /// The system style for a type role, scaling with Dynamic Type.
    static func forge(_ role: TypeRole) -> Font {
        let font = Font.system(role.appleStyle.textStyle)
        return role.tabularNumbers ? font.monospacedDigit() : font
    }
}

public extension AppleTextStyle {
    /// The SwiftUI text style.
    var textStyle: Font.TextStyle {
        switch self {
        case .largeTitle: .largeTitle
        case .title: .title
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .body: .body
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption
        case .caption2: .caption2
        }
    }
}

public extension Animation {
    /// A spring as long as the motion token, with no bounce: interrupted, it keeps its velocity.
    static func forge(duration: Double = Tokens.Motion.Duration.standard) -> Animation {
        .smooth(duration: duration)
    }

    /// A timing curve from the motion tokens, for motion nothing interrupts (a reveal, a timed
    /// fill).
    static func forge(duration: Double = Tokens.Motion.Duration.standard, easing: CubicBezier) -> Animation {
        .timingCurve(easing.x1, easing.y1, easing.x2, easing.y2, duration: duration)
    }
}
