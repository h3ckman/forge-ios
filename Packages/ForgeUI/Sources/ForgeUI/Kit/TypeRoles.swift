// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// What a piece of the kit's text is for. Kit views name each text's role with
/// `textRole(_:)`, so one type override (the Gallery's Type lab) restyles
/// every title, header, body, caption, button and number at once, and does nothing when
/// there's none.
public enum TextRole: String, CaseIterable, Identifiable, Hashable, Sendable {
    /// Navigation and page titles, and a sheet's big title.
    case title
    /// Section headers and card titles.
    case header
    /// Running text: summaries, details, status lines.
    case body
    /// Small marks and notes.
    case caption
    /// The words on buttons and chips.
    case button
    /// Counts, temperatures, times and code: text read character by character.
    case number

    public var id: String { rawValue }

    /// The text style an override's size or family scales with when it names no style.
    public var textStyle: Font.TextStyle {
        switch self {
        case .title: .title
        case .header: .headline
        case .body: .body
        case .caption: .caption
        case .button: .body
        case .number: .body
        }
    }
}

/// Changes to how text is set. Every value is optional: nil keeps the text as designed.
public struct TextOverride: Hashable, Sendable {
    /// How many lines text may take.
    public enum Lines: Hashable, Sendable {
        /// As many as it needs.
        case wrap
        /// At most this many, then it truncates.
        case limit(Int)
    }

    /// The text style the font starts from; with `size`, the style the size scales with.
    public var style: Font.TextStyle?
    /// The size in points at the default text size; it still scales with Dynamic Type.
    public var size: Double?
    /// An installed font family by name; nil is the system font.
    public var family: String?
    public var weight: Font.Weight?
    public var width: Font.Width?
    public var design: Font.Design?
    /// Extra space between letters, in points.
    public var tracking: Double?
    /// Extra space between lines, in points.
    public var lineSpacing: Double?
    public var textCase: Text.Case?
    public var lines: Lines?
    public var truncation: Text.TruncationMode?
    public var alignment: TextAlignment?
    /// Digits of one width, so numbers that change in place don't jump. Only `true` changes anything.
    public var monospacedDigits: Bool?
    /// How far text may shrink to fit before it truncates, 0…1.
    public var minimumScale: Double?
    /// The text sizes the text follows; outside them it stays at the nearest end.
    public var typeSizes: ClosedRange<DynamicTypeSize>?

    public init(style: Font.TextStyle? = nil, size: Double? = nil, family: String? = nil, weight: Font.Weight? = nil,
                width: Font.Width? = nil, design: Font.Design? = nil, tracking: Double? = nil, lineSpacing: Double? = nil,
                textCase: Text.Case? = nil, lines: Lines? = nil, truncation: Text.TruncationMode? = nil,
                alignment: TextAlignment? = nil, monospacedDigits: Bool? = nil, minimumScale: Double? = nil,
                typeSizes: ClosedRange<DynamicTypeSize>? = nil) {
        self.style = style
        self.size = size
        self.family = family
        self.weight = weight
        self.width = width
        self.design = design
        self.tracking = tracking
        self.lineSpacing = lineSpacing
        self.textCase = textCase
        self.lines = lines
        self.truncation = truncation
        self.alignment = alignment
        self.monospacedDigits = monospacedDigits
        self.minimumScale = minimumScale
        self.typeSizes = typeSizes
    }

    /// Whether it changes nothing.
    public var isEmpty: Bool { self == TextOverride() }

    /// How many values it sets.
    public var count: Int {
        let set: [Bool] = [style != nil, size != nil, family != nil, weight != nil, width != nil, design != nil,
                           tracking != nil, lineSpacing != nil, textCase != nil, lines != nil, truncation != nil,
                           alignment != nil, monospacedDigits != nil, minimumScale != nil, typeSizes != nil]
        return set.filter { $0 }.count
    }

    /// This override with `other`'s values on top, where it sets them.
    public func merging(_ other: TextOverride?) -> TextOverride {
        guard let other else { return self }
        return TextOverride(style: other.style ?? style, size: other.size ?? size, family: other.family ?? family,
                            weight: other.weight ?? weight, width: other.width ?? width, design: other.design ?? design,
                            tracking: other.tracking ?? tracking, lineSpacing: other.lineSpacing ?? lineSpacing,
                            textCase: other.textCase ?? textCase, lines: other.lines ?? lines,
                            truncation: other.truncation ?? truncation, alignment: other.alignment ?? alignment,
                            monospacedDigits: other.monospacedDigits ?? monospacedDigits,
                            minimumScale: other.minimumScale ?? minimumScale, typeSizes: other.typeSizes ?? typeSizes)
    }
}

extension EnvironmentValues {
    /// Type overrides by role, which `textRole(_:)` applies on top of `textOverrideForAll`.
    @Entry public var textOverrides: [TextRole: TextOverride] = [:]
    /// The type override for all text.
    @Entry public var textOverrideForAll = TextOverride()
}

public extension View {
    /// Marks this text as playing `role`, so the role's override (and the one for all text)
    /// applies to it. Put it on the text first, before its own `font` and line modifiers, so
    /// the override wins over them; with no override it changes nothing.
    func textRole(_ role: TextRole) -> some View {
        modifier(TextRoleModifier(role: role))
    }

    /// Sets type overrides for everything in this view: `all` through the environment's text
    /// values, so it also reaches native controls wherever they take their text from the
    /// environment, and each role's for the text marked with `textRole(_:)`. Text that sets
    /// its own font keeps it unless it names a role; bars and other chrome UIKit draws keep
    /// the system's type.
    func textOverrides(_ roles: [TextRole: TextOverride], all: TextOverride = TextOverride()) -> some View {
        modifier(TextOverridesModifier(roles: roles, all: all))
    }
}

/// The root of a set of overrides. Its structure never changes with the values, so turning
/// overrides on and off keeps the state of everything under it.
private struct TextOverridesModifier: ViewModifier {
    let roles: [TextRole: TextOverride]
    let all: TextOverride

    func body(content: Content) -> some View {
        content
            .fontWeight(all.weight)
            .fontWidth(all.width)
            .fontDesign(all.design)
            .tracking(all.tracking ?? 0)
            .modifier(TextOverrideModifier(override: all, role: nil))
            .environment(\.textOverrides, roles)
            .environment(\.textOverrideForAll, all)
    }
}

private struct TextRoleModifier: ViewModifier {
    let role: TextRole
    @Environment(\.textOverrides) private var roles
    @Environment(\.textOverrideForAll) private var all

    func body(content: Content) -> some View {
        let override = all.merging(roles[role])
        content
            .modifier(FontTraits(override: override))
            .modifier(TextOverrideModifier(override: override, role: role))
    }
}

/// Weight, width, design and tracking, each set only when the override names it: unset, they
/// would undo what a container set higher up. `fontWeight(nil)` and its kin reset rather than
/// inherit, and SwiftUI doesn't expose the inherited value, so each is applied in a branch; the
/// branch flips only when an override is switched on or off, on text that holds no state.
private struct FontTraits: ViewModifier {
    let override: TextOverride

    func body(content: Content) -> some View {
        content
            .ifSet(override.weight) { $0.fontWeight($1) }
            .ifSet(override.width) { $0.fontWidth($1) }
            .ifSet(override.design) { $0.fontDesign($1) }
            .ifSet(override.tracking) { $0.tracking($1) }
    }
}

private extension View {
    @ViewBuilder func ifSet<Value>(_ value: Value?, _ apply: (Self, Value) -> some View) -> some View {
        if let value { apply(self, value) } else { self }
    }
}

/// Everything but weight, width, design and tracking, each value changed only when the
/// override sets it.
private struct TextOverrideModifier: ViewModifier {
    let override: TextOverride
    let role: TextRole?

    func body(content: Content) -> some View {
        let override = override
        content
            .modifier(FontOverride(override: override, style: override.style ?? role?.textStyle ?? .body))
            .transformEnvironment(\.lineSpacing) { if let value = override.lineSpacing { $0 = value } }
            .transformEnvironment(\.textCase) { if let value = override.textCase { $0 = value } }
            .transformEnvironment(\.lineLimit) { limit in
                switch override.lines {
                case .wrap: limit = nil
                case .limit(let lines): limit = lines
                case nil: break
                }
            }
            .transformEnvironment(\.truncationMode) { if let value = override.truncation { $0 = value } }
            .transformEnvironment(\.multilineTextAlignment) { if let value = override.alignment { $0 = value } }
            .transformEnvironment(\.minimumScaleFactor) { if let value = override.minimumScale { $0 = value } }
            // Outside the font, so a size that scales sees the limited text size.
            .transformEnvironment(\.dynamicTypeSize) { size in
                if let range = override.typeSizes { size = min(max(size, range.lowerBound), range.upperBound) }
            }
    }
}

/// The font: replaced when the override names a style, size or family, and given tabular
/// digits when it asks for them; otherwise the one the text was designed with.
private struct FontOverride: ViewModifier {
    let override: TextOverride
    let style: Font.TextStyle
    @ScaledMetric private var scaledSize: Double

    init(override: TextOverride, style: Font.TextStyle) {
        self.override = override
        self.style = style
        _scaledSize = ScaledMetric(wrappedValue: override.size ?? 0, relativeTo: style)
    }

    func body(content: Content) -> some View {
        let replacement = replacement
        let monospacedDigits = override.monospacedDigits == true
        content.transformEnvironment(\.font) { font in
            if let replacement { font = replacement }
            if monospacedDigits { font = (font ?? .body).monospacedDigit() }
        }
    }

    private var replacement: Font? {
        if let family = override.family {
            // A family's own size scales with the style, so it follows Dynamic Type too.
            return .custom(family, size: override.size ?? Self.pointSize(of: style), relativeTo: style)
        }
        if override.size != nil { return .system(size: scaledSize, weight: nil, design: override.design) }
        if override.style != nil { return .system(style, design: override.design, weight: nil) }
        return nil
    }

    /// The style's size at the default text size, read from the system rather than copied.
    private static func pointSize(of style: Font.TextStyle) -> Double {
        #if canImport(UIKit)
        let traits = UITraitCollection(preferredContentSizeCategory: .large)
        return UIFont.preferredFont(forTextStyle: uiStyle(style), compatibleWith: traits).pointSize
        #elseif canImport(AppKit)
        return NSFont.preferredFont(forTextStyle: nsStyle(style)).pointSize
        #endif
    }

    #if canImport(UIKit)
    private static func uiStyle(_ style: Font.TextStyle) -> UIFont.TextStyle {
        switch style {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }
    #elseif canImport(AppKit)
    private static func nsStyle(_ style: Font.TextStyle) -> NSFont.TextStyle {
        switch style {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }
    #endif
}

#Preview("Text roles") {
    VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
        SectionHeader(Text(verbatim: "Printers"), count: 3)
        Button {} label: {
            ModelCard(title: Text(verbatim: "Temperature tower"), source: Text(verbatim: "PETG, 31 g, about two hours."),
                      marks: [CardMark(id: "model", title: Text(verbatim: "Model"), systemImage: "cube")]) {
                Color.orange
            }
        }
        .buttonStyle(.card)
        .frame(width: 220)
    }
    .padding()
    .textOverrides([.header: TextOverride(design: .serif, textCase: .uppercase),
                    .number: TextOverride(weight: .black, monospacedDigits: true)],
                   all: TextOverride(width: .condensed, tracking: 0.5))
}
