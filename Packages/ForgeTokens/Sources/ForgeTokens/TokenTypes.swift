// SPDX-License-Identifier: MPL-2.0

/// Forge's design tokens: every color, spacing step, radius, type role, and duration the
/// apps share, generated from forge's `design/tokens/*.tokens.json` (forge docs/ui-design.md,
/// "Design system: unique but unified"). The values are plain numbers; `ForgeUI` maps
/// them to SwiftUI.
public enum Tokens {}

/// An sRGB color with components from 0 to 1.
public struct TokenColor: Hashable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public var opacity: Double

    public init(red: Double, green: Double, blue: Double, opacity: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.opacity = opacity
    }

    /// The color as `#rrggbb`, or `#rrggbbaa` when it isn't opaque.
    public var hex: String {
        func byte(_ c: Double) -> String {
            let v = Int((min(max(c, 0), 1) * 255).rounded())
            let digits = String(v, radix: 16)
            return v < 16 ? "0" + digits : digits
        }
        return "#" + byte(red) + byte(green) + byte(blue) + (opacity < 1 ? byte(opacity) : "")
    }
}

/// A color role with a value for each appearance: light and dark, each with and without
/// increased contrast.
public struct AdaptiveColor: Hashable, Sendable {
    public var light: TokenColor
    public var dark: TokenColor
    public var lightIncreasedContrast: TokenColor
    public var darkIncreasedContrast: TokenColor

    public init(light: TokenColor, dark: TokenColor, lightIncreasedContrast: TokenColor, darkIncreasedContrast: TokenColor) {
        self.light = light
        self.dark = dark
        self.lightIncreasedContrast = lightIncreasedContrast
        self.darkIncreasedContrast = darkIncreasedContrast
    }

    /// The value for an appearance.
    public func resolved(dark isDark: Bool, increasedContrast: Bool) -> TokenColor {
        switch (isDark, increasedContrast) {
        case (false, false): light
        case (true, false): dark
        case (false, true): lightIncreasedContrast
        case (true, true): darkIncreasedContrast
        }
    }
}

/// An easing curve as the control points of a cubic Bézier from (0, 0) to (1, 1).
public struct CubicBezier: Hashable, Sendable {
    public var x1: Double
    public var y1: Double
    public var x2: Double
    public var y2: Double

    public init(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) {
        self.x1 = x1
        self.y1 = y1
        self.x2 = x2
        self.y2 = y2
    }
}

/// Apple's text styles, which scale with Dynamic Type.
public enum AppleTextStyle: String, Hashable, Sendable, CaseIterable {
    case largeTitle, title, title2, title3, headline, subheadline, body, callout, footnote, caption, caption2
}

/// A type role: the system style each platform uses, and the default size for the web.
public struct TypeRole: Hashable, Sendable {
    /// The Dynamic Type style on Apple platforms.
    public var appleStyle: AppleTextStyle
    /// The Material 3 type-scale role on Android (`titleLarge`, `bodyMedium`, …).
    public var materialStyle: String
    /// The default size in points, for platforms without a system scale.
    public var size: Double
    /// The CSS weight, 100 to 900.
    public var weight: Int
    /// The line height as a multiple of the size.
    public var lineHeight: Double
    /// Whether digits all have the same width, so values that change in place don't jump.
    public var tabularNumbers: Bool

    public init(appleStyle: AppleTextStyle, materialStyle: String, size: Double, weight: Int, lineHeight: Double,
                tabularNumbers: Bool) {
        self.appleStyle = appleStyle
        self.materialStyle = materialStyle
        self.size = size
        self.weight = weight
        self.lineHeight = lineHeight
        self.tabularNumbers = tabularNumbers
    }
}
