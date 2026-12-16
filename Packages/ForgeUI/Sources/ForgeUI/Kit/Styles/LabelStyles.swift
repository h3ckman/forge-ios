// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A `Label` in a capsule: badges, chips, marks, readings and instructions. One style with a fill
/// and a size, instead of a capsule drawn per component (rule 49). The label stays iOS's own, so
/// it reads as one element by its title and keeps its icon and title from the caller.
///
/// - `quiet`: iOS's tertiary fill, for metadata chips in rows and cards.
/// - `accent`: a wash of the environment's tint behind the label in the tint. Set the color with
///   `.tint(_:)`: `.labelStyle(.capsule(.accent)).tint(stateColor)`.
/// - `tinted(color)`: shorthand for `accent` with `.tint(color)` set inside the label.
/// - `glass`: Liquid Glass, for controls' status over content.
/// - `darkGlass`: glass drawn dark, for status over a picture or a camera feed (rule 48).
/// - `scrim(color)`: a solid dark capsule (or `color`) with white words, darker with Reduce
///   Transparency and outlined with Increase Contrast, for instructions over bright pictures.
///
/// Its size is iOS's `ControlSize`, given or from `.controlSize(_:)`: mini for chips in rows,
/// small for badges and marks, regular for a state's badge, large for coaching and instructions
/// (the caller's own text, at least a touch target tall).
public struct CapsuleLabelStyle: LabelStyle {
    public enum Fill: Sendable {
        case quiet
        case tinted(Color)
        case accent
        case glass
        case darkGlass
        case scrim(Color? = nil)
    }

    private let fill: Fill
    private let size: ControlSize?
    private let tint: AnyShapeStyle?
    private let tintsTitle: Bool
    private let showsTitle: Bool
    private var drawsInheritedTint = false

    /// The label draws in the environment's tint (`TintShapeStyle`), so one color reaches the
    /// icon, the title and the `accent` wash.
    ///
    /// - Parameters:
    ///   - tint: Sets the tint inside the label and draws the icon in it, and the title too unless
    ///     `tintsTitle` is false; for a capsule on glass or the quiet fill with a colored icon.
    ///     A concrete style, never `.tint` itself, which would refer to itself: to draw in the
    ///     inherited tint, use `drawingInheritedTint()`.
    ///   - showsTitle: False draws the icon alone, for a row of marks too narrow for their words;
    ///     VoiceOver still reads the title.
    public init(_ fill: Fill = .quiet, size: ControlSize? = nil, tint: AnyShapeStyle? = nil, tintsTitle: Bool = true,
                showsTitle: Bool = true) {
        self.fill = fill
        self.size = size
        self.tint = tint
        self.tintsTitle = tintsTitle
        self.showsTitle = showsTitle
    }

    public func makeBody(configuration: Configuration) -> some View {
        CapsuleLabel(configuration: configuration, fill: fill, size: size, drawsTint: drawsTint, tintsTitle: tintsTitle,
                     showsTitle: showsTitle)
            .modifier(SetsTint(style: tintInside))
    }

    /// The same capsule drawn in the tint it inherits, setting none of its own: `.tint(.tint)`
    /// would make the tint refer to itself, which SwiftUI resolves forever.
    public func drawingInheritedTint() -> CapsuleLabelStyle {
        var style = self
        style.drawsInheritedTint = true
        return style
    }

    /// The tint the label sets for itself; nil keeps the one it inherits.
    private var tintInside: AnyShapeStyle? {
        if let tint { return tint }
        if case .tinted(let color) = fill { return AnyShapeStyle(color) }
        return nil
    }

    private var drawsTint: Bool {
        switch fill {
        case .tinted, .accent: true
        default: tint != nil || drawsInheritedTint
        }
    }
}

private struct CapsuleLabel: View {
    let configuration: LabelStyleConfiguration
    let fill: CapsuleLabelStyle.Fill
    let size: ControlSize?
    let drawsTint: Bool
    let tintsTitle: Bool
    let showsTitle: Bool
    @Environment(\.controlSize) private var environmentSize
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dynamicTypeSize) private var typeSize

    private var resolved: ControlSize { size ?? environmentSize }
    /// One line, except at the accessibility text sizes, where a title wraps rather than
    /// truncates (nothing clipped at AX3).
    private var lines: Int? { typeSize.isAccessibilitySize ? nil : 1 }
    /// A capsule, or a rounded card where a title may wrap, so a second line's corners stay clear.
    private var shape: AnyShape {
        typeSize.isAccessibilitySize ? AnyShape(.rect(cornerRadius: Tokens.Radius.l, style: .continuous)) : AnyShape(.capsule)
    }
    private var isLarge: Bool { resolved == .large || resolved == .extraLarge }

    var body: some View {
        HStack(spacing: isLarge ? Tokens.Spacing.s : Tokens.Spacing.xs) {
            configuration.icon
                .symbolRenderingMode(.hierarchical)
                .modifier(Tinted(isOn: drawsTint))
            if showsTitle { title }
        }
        .padding(.horizontal, isLarge ? Tokens.Spacing.l : Tokens.Spacing.s)
        .padding(.vertical, verticalPadding)
        .frame(minHeight: isLarge ? Tokens.Size.hitTarget : nil)
        .modifier(CapsuleFill(fill: fill, shape: shape, contrast: contrast, reduceTransparency: reduceTransparency))
        .accessibilityElement(children: .combine)
        .modifier(SpokenTitle(title: configuration.title, isDrawn: showsTitle))
    }

    @ViewBuilder private var title: some View {
        let styled = configuration.title.modifier(Tinted(isOn: drawsTint && tintsTitle))
        switch resolved {
        case .mini:
            styled.textRole(.caption).font(.caption.weight(.medium)).monospacedDigit().lineLimit(lines)
        case .small:
            styled.textRole(.caption).font(.caption.weight(.semibold)).monospacedDigit().lineLimit(lines)
        case .large, .extraLarge:
            styled.multilineTextAlignment(.leading)
        default:
            styled.textRole(.body).font(.forge(Tokens.Typography.callout).weight(.semibold)).monospacedDigit().lineLimit(lines)
        }
    }

    private var verticalPadding: Double {
        switch resolved {
        case .mini: Tokens.Spacing.xxs
        case .large, .extraLarge: Tokens.Spacing.s
        default: Tokens.Spacing.xs
        }
    }
}

/// When the title isn't drawn, VoiceOver still reads it in place of the icon's name.
private struct SpokenTitle: ViewModifier {
    let title: LabelStyleConfiguration.Title
    let isDrawn: Bool

    func body(content: Content) -> some View {
        if isDrawn { content } else { content.accessibilityRepresentation { title } }
    }
}

/// The tint as the foreground; otherwise the label keeps the style it inherits.
private struct Tinted: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        if isOn { content.foregroundStyle(.tint) } else { content }
    }
}

private struct SetsTint: ViewModifier {
    let style: AnyShapeStyle?

    func body(content: Content) -> some View {
        if let style { content.tint(style) } else { content }
    }
}

private struct CapsuleFill: ViewModifier {
    let fill: CapsuleLabelStyle.Fill
    let shape: AnyShape
    let contrast: ColorSchemeContrast
    let reduceTransparency: Bool

    func body(content: Content) -> some View {
        switch fill {
        case .quiet:
            content.background(.fill.tertiary, in: shape)
        case .tinted, .accent:
            content.background(.tint.opacity(StyleMetrics.tintWash), in: shape)
        case .glass:
            content.glassEffect(.regular, in: shape)
        case .darkGlass:
            content.glassEffect(.regular, in: shape).environment(\.colorScheme, .dark)
        case .scrim(let color):
            let solid = reduceTransparency || contrast == .increased
            content
                .background(color ?? .black.opacity(solid ? StyleMetrics.scrimOpacityHigh : StyleMetrics.scrimOpacity),
                            in: shape)
                .overlay {
                    if contrast == .increased {
                        shape.stroke(.white.opacity(StyleMetrics.scrimOpacity), lineWidth: StyleMetrics.contrastOutline * 2).clipShape(shape)
                    }
                }
                .environment(\.colorScheme, .dark)
        }
    }
}

public extension LabelStyle where Self == CapsuleLabelStyle {
    /// A label in a capsule: `.labelStyle(.capsule(.glass))`, `.labelStyle(.capsule(.accent)).tint(color)`.
    static func capsule(_ fill: CapsuleLabelStyle.Fill = .quiet, size: ControlSize? = nil,
                        tint: AnyShapeStyle? = nil, showsTitle: Bool = true) -> CapsuleLabelStyle {
        CapsuleLabelStyle(fill, size: size, tint: tint, showsTitle: showsTitle)
    }

    /// A dark capsule over a picture, for instructions and readings.
    static var overlayCapsule: CapsuleLabelStyle { CapsuleLabelStyle(.scrim(), size: .small) }
}

/// A feature: a label with a tile for its icon (What's New, guides, a welcome's list), the tile
/// beside the words, or above them at the accessibility text sizes, where a row has no room for
/// both (rule 44).
public struct FeatureLabelStyle: LabelStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        FeatureLabel(configuration: configuration)
    }

    private struct FeatureLabel: View {
        let configuration: LabelStyleConfiguration
        @Environment(\.dynamicTypeSize) private var typeSize

        var body: some View {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
                : AnyLayout(HStackLayout(alignment: .center, spacing: Tokens.Spacing.l))
            layout {
                configuration.icon
                configuration.title
            }
            .accessibilityElement(children: .combine)
        }
    }
}

public extension LabelStyle where Self == FeatureLabelStyle {
    /// A tile beside the words, above them at accessibility sizes: `.labelStyle(.feature)`.
    static var feature: FeatureLabelStyle { FeatureLabelStyle() }
}

/// A label with its symbol above its title, centered: a tool picker, a grid of symbols, a
/// shelf of spools. It restyles SwiftUI's own `Label`, so the label keeps its accessibility (one
/// element, read by its title) and works inside buttons with any button style. The symbol takes
/// the surrounding font; the title is a caption unless it sets its own.
///
/// ```swift
/// Button { generate() } label: { Label("Generate", systemImage: "wand.and.stars") }
///     .labelStyle(.symbolCaption)
///     .buttonStyle(.glass)
/// ```
public struct SymbolCaptionLabelStyle: LabelStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: Tokens.Spacing.xs) {
            configuration.icon
                .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
            configuration.title
                .font(.caption)
                .multilineTextAlignment(.center)
        }
    }
}

public extension LabelStyle where Self == SymbolCaptionLabelStyle {
    /// The symbol above its title, centered.
    static var symbolCaption: SymbolCaptionLabelStyle { SymbolCaptionLabelStyle() }
}

#Preview("Symbol and caption") {
    HStack(spacing: Tokens.Spacing.l) {
        Label("Nozzle", systemImage: "flame")
        Label { Text("Spool") } icon: { Image(ForgeSymbol.spool) }
        Button {} label: { Label("Generate", systemImage: "wand.and.stars") }
            .buttonStyle(.glass)
    }
    .font(.title)
    .labelStyle(.symbolCaption)
}
