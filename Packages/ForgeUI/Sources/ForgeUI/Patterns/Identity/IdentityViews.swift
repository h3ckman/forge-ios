// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A thing's symbol in its own color: a white SF Symbol on a filled circle, the way Reminders
/// draws a list and Home a room. It says what a thing is (rule 36), so it carries no action and
/// sits beside the thing's name, never in place of it (rule 42). Its size follows Dynamic Type.
public struct IdentityBadge: View {
    public enum Size: Sendable, CaseIterable { case small, regular, large, hero }

    private let color: IdentityColor
    private let symbol: String
    @ScaledMetric private var side: Double

    public init(color: IdentityColor, symbol: String, size: Size = .regular) {
        self.color = color
        self.symbol = symbol
        // Sizes in step with IconTile's, so a badge and a tile side by side line up.
        switch size {
        case .small: _side = ScaledMetric(wrappedValue: 28, relativeTo: .body)
        case .regular: _side = ScaledMetric(wrappedValue: Tokens.Size.hitTarget, relativeTo: .body)
        case .large: _side = ScaledMetric(wrappedValue: 64, relativeTo: .title)
        case .hero: _side = ScaledMetric(wrappedValue: 96, relativeTo: .largeTitle)
        }
    }

    public init(_ touch: PersonalTouch, size: Size = .regular) {
        self.init(color: touch.color, symbol: touch.symbol, size: size)
    }

    public var body: some View {
        Image(systemName: symbol)
            .font(.system(size: side * 0.46, weight: .semibold))
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(.white)
            .frame(width: side, height: side)
            .background(color.symbolFill.gradient, in: .circle)
            .contentTransition(.symbolEffect(.replace))
            .accessibilityHidden(true)
    }
}

/// A printer's color as a small dot, for rows, widgets and the Live Activity, where a badge
/// would crowd the name. Always beside the name it belongs to (rule 42).
public struct IdentityDot: View {
    private let color: IdentityColor
    @ScaledMetric(relativeTo: .caption) private var side = Tokens.Size.statusDot

    public init(_ color: IdentityColor) { self.color = color }

    public var body: some View {
        Circle()
            .fill(color.color)
            .frame(width: side, height: side)
            .accessibilityHidden(true)
    }
}

/// What fills a thing's hero: its generated art, the person's own photo, or its color alone.
/// It fills whatever frame it's given; clip it to the shape it sits in. Without a photo to show,
/// a photo hero falls back to the color.
public struct IdentityHero: View {
    private let touch: PersonalTouch
    private let photo: Image?
    private let label: Text?

    /// - Parameters:
    ///   - photo: the person's picture, for a `.photo` hero. The app keeps it; the touch only
    ///     records that there is one.
    ///   - label: what VoiceOver reads; nil hides the hero as decoration beside a name.
    public init(_ touch: PersonalTouch, photo: Image? = nil, label: Text? = nil) {
        self.touch = touch
        self.photo = photo
        self.label = label
    }

    public var body: some View {
        Group {
            switch touch.hero {
            case .art(let recipe):
                GeneratedArt(recipe)
            case .photo where photo != nil:
                Color.clear.overlay { photo?.resizable().scaledToFill() }.clipped()
            case .photo, .color:
                ColorHero(color: touch.color, symbol: touch.symbol)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(label ?? Text(verbatim: ""))
        .accessibilityAddTraits(label == nil ? [] : .isImage)
        .accessibilityHidden(label == nil)
    }
}

/// The plain hero: the color's own gradient toward its companion, with the symbol large and
/// faint, the way Home fills a room with no wallpaper.
private struct ColorHero: View {
    let color: IdentityColor
    let symbol: String

    var body: some View {
        LinearGradient(colors: [color.color, color.companion], startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay(alignment: .bottomTrailing) {
                GeometryReader { proxy in
                    let side = min(proxy.size.width, proxy.size.height) * 0.9
                    Image(systemName: symbol)
                        .font(.system(size: side * 0.7, weight: .bold))
                        .foregroundStyle(.white.opacity(0.16))
                        .rotationEffect(.degrees(-12))
                        .frame(width: side, height: side)
                        .position(x: proxy.size.width - side * 0.3, y: proxy.size.height - side * 0.25)
                }
            }
            .clipped()
    }
}

/// A card for a thing with a personal touch: its hero across the top, its badge where the hero
/// meets the card, then its name, one line, and an accessory such as a state badge. It's a
/// `GroupBox` in the card style; the touch colors only the hero and the badge, never the text or
/// controls (rule 32).
public struct IdentityCard<Accessory: View>: View {
    private let touch: PersonalTouch
    private let photo: Image?
    private let title: Text
    private let subtitle: Text?
    private let accessory: Accessory
    @ScaledMetric(relativeTo: .body) private var heroHeight = 96.0

    public init(_ touch: PersonalTouch, photo: Image? = nil, title: Text, subtitle: Text? = nil,
                @ViewBuilder accessory: () -> Accessory) {
        self.touch = touch
        self.photo = photo
        self.title = title
        self.subtitle = subtitle
        self.accessory = accessory()
    }

    public var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 0) {
                IdentityHero(touch, photo: photo)
                    .frame(height: heroHeight)
                    .frame(maxWidth: .infinity)
                    .clipShape(ConcentricRectangle())
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    IdentityBadge(touch, size: .regular)
                        .overlay { Circle().strokeBorder(.background, lineWidth: 3) }
                        .padding(.top, -Tokens.Size.hitTarget / 2)
                    title
                        .textRole(.header)
                        .font(.headline)
                        .lineLimit(2)
                    if let subtitle {
                        subtitle
                            .textRole(.caption)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    accessory
                        .padding(.top, Tokens.Spacing.xxs)
                }
                .padding(.horizontal, Tokens.Spacing.s)
                .padding(.bottom, Tokens.Spacing.s)
            }
        }
        .groupBoxStyle(.card(spacing: 0, padding: 0))
        .accessibilityElement(children: .combine)
    }
}

public extension IdentityCard where Accessory == EmptyView {
    init(_ touch: PersonalTouch, photo: Image? = nil, title: Text, subtitle: Text? = nil) {
        self.init(touch, photo: photo, title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// The top of a thing's own page: its hero runs up under the navigation bar's glass, stretches
/// when the page is pulled down, and fades into the page's own background so the name below it
/// sits on the theme's colors. `backgroundExtensionEffect()` carries the hero under the glass and
/// beside a sidebar. Put it first in a `ScrollView` and let the page's toolbar float over it;
/// controls over the hero (Edit Look) take `.buttonStyle(.glass)`, since glass belongs on
/// controls over media (rule 33).
public struct IdentityHeroHeader<Overlay: View, Below: View>: View {
    private let touch: PersonalTouch
    private let photo: Image?
    private let overlay: Overlay
    private let below: Below
    @ScaledMetric(relativeTo: .largeTitle) private var heroHeight = 280.0
    @Environment(\.forgeMotion) private var motion

    /// - Parameters:
    ///   - overlay: controls that sit on the hero, at its bottom edge.
    ///   - below: the name, state and anything else under the hero, on the page's background.
    public init(_ touch: PersonalTouch, photo: Image? = nil, @ViewBuilder overlay: () -> Overlay,
                @ViewBuilder below: () -> Below) {
        self.touch = touch
        self.photo = photo
        self.overlay = overlay()
        self.below = below()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            hero
            below
                .padding(.horizontal, Tokens.Spacing.l)
        }
    }

    private var hero: some View {
        let height = heroHeight
        let parallax = !motion.reduced
        return IdentityHero(touch, photo: photo)
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .clipped()
            .backgroundExtensionEffect()
            .overlay(alignment: .bottom) {
                // The hero settles into the page's background, so the page reads as one surface.
                Rectangle()
                    .fill(.background)
                    .frame(height: height * 0.32)
                    .mask {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    }
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .bottomTrailing) {
                overlay.padding(Tokens.Spacing.l)
            }
            .overlay(alignment: .bottomLeading) {
                IdentityBadge(touch, size: .large)
                    .overlay { Circle().strokeBorder(.background, lineWidth: 4) }
                    .padding(.leading, Tokens.Spacing.l)
                    .offset(y: Tokens.Spacing.xl)
            }
            .visualEffect { content, proxy in
                let pull = proxy.frame(in: .scrollView(axis: .vertical)).minY
                // Pulled down: the hero grows from its bottom edge. Scrolled up: it drifts at
                // half speed, unless Reduce Motion is on.
                let stretch = pull > 0 ? 1 + pull / height : 1
                return content
                    .scaleEffect(stretch, anchor: .bottom)
                    .offset(y: pull < 0 && parallax ? -pull * 0.4 : 0)
            }
            .padding(.bottom, Tokens.Spacing.xl)
            .zIndex(1)
    }
}

public extension IdentityHeroHeader where Overlay == EmptyView {
    init(_ touch: PersonalTouch, photo: Image? = nil, @ViewBuilder below: () -> Below) {
        self.init(touch, photo: photo, overlay: { EmptyView() }, below: below)
    }
}

#Preview("Badges and cards") {
    ScrollView {
        HStack {
            ForEach(IdentityBadge.Size.allCases, id: \.self) { size in
                IdentityBadge(color: .teal, symbol: "printer.fill", size: size)
            }
        }
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.m) {
            ForEach(PersonalTouch.presets) { preset in
                IdentityCard(preset.touch, title: Text(preset.name), subtitle: Text(verbatim: "Ready")) {
                    PrinterStateBadge(.idle)
                }
            }
        }
        .padding()
    }
}
