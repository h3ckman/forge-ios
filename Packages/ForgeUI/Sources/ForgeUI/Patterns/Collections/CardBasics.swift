// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

// What every card shares: its sizes and edges, read from the environment by both card styles
// (`.groupBoxStyle(.card)`, `.buttonStyle(.card)`); its solid surface; its states (loading,
// selected, disabled, error, offline); the pinned mark; and the link that zooms it into its page.
// Cards are solid; glass stays on the control layer (`docs/conventions/ui.md` rule 33).

/// How big a card is drawn, and the narrowest column it fits in a grid.
public enum CardSize: String, CaseIterable, Identifiable, Sendable {
    /// Art and a title, for dense grids and three-row shelves.
    case compact
    /// Art, a title, a line and marks: the default in grids and shelves.
    case regular
    /// Bigger art and a longer summary, for a featured row.
    case large
    /// Art beside the words, two columns wide in a grid.
    case wide
    /// Art to the card's edges, its words on a scrim over the art.
    case fullBleed

    public var id: String { rawValue }

    public var name: LocalizedStringResource {
        switch self {
        case .compact: LocalizedStringResource("Compact", bundle: .module, comment: "Card size: name")
        case .regular: LocalizedStringResource("Regular", bundle: .module, comment: "Card size: name")
        case .large: LocalizedStringResource("Large", bundle: .module, comment: "Card size: name")
        case .wide: LocalizedStringResource("Wide", bundle: .module, comment: "Card size: name")
        case .fullBleed: LocalizedStringResource("Full Bleed", bundle: .module, comment: "Card size: name")
        }
    }

    /// The art's width over its height.
    public var artAspect: CGFloat {
        switch self {
        case .compact: 1
        case .regular: 4 / 3
        case .large: 1
        case .wide: 1
        case .fullBleed: 16 / 10
        }
    }

    /// The narrowest a grid column holding this size gets (`GridItem(.adaptive(minimum:))`).
    /// Our own design values: two compact cards beside a third on the narrowest iPhone, two
    /// regular ones, one large or wide one; on iPad four to six regular ones.
    public var minimumWidth: CGFloat {
        switch self {
        case .compact: 100
        case .regular: 150
        case .large: 220
        case .wide: 300
        case .fullBleed: 300
        }
    }

    /// `minimumWidth` at a text size: doubled at the accessibility sizes, so a column holds
    /// fewer, wider cards and their words still fit (rule 44). Read `dynamicTypeSize` from the
    /// environment and pass it here.
    public func minimumWidth(for typeSize: DynamicTypeSize) -> CGFloat {
        minimumWidth * (typeSize.isAccessibilitySize ? 2 : 1)
    }

    /// The lines a card's title may take at this size.
    var titleLines: Int { self == .compact ? 1 : 2 }

    /// How far a card of this size insets its content from its edges.
    var contentPadding: Double { self == .compact ? Tokens.Spacing.m : Tokens.Spacing.l }
}

/// What sets a card apart from the page it sits on.
public enum CardEdge: String, CaseIterable, Identifiable, Sendable {
    /// The card's own color only.
    case none
    /// A hairline in the system's separator color, which follows Increase Contrast.
    case border
    /// A soft shadow under the card; it doesn't show on a black page in Dark.
    case shadow
    /// The hairline and a fainter shadow.
    case borderAndShadow

    public var id: String { rawValue }

    public var name: LocalizedStringResource {
        switch self {
        case .none: LocalizedStringResource("None", bundle: .module, comment: "Card edge: name")
        case .border: LocalizedStringResource("Border", bundle: .module, comment: "Card edge: name")
        case .shadow: LocalizedStringResource("Shadow", bundle: .module, comment: "Card edge: name")
        case .borderAndShadow: LocalizedStringResource("Border and Shadow", bundle: .module, comment: "Card edge: name")
        }
    }

    var hasBorder: Bool { self == .border || self == .borderAndShadow }

    var shadowOpacity: Double {
        switch self {
        case .none, .border: 0
        case .shadow: 0.08
        case .borderAndShadow: 0.06
        }
    }
}

public extension EnvironmentValues {
    /// The size of the cards inside, as `controlSize` is for controls.
    @Entry var cardSize: CardSize = .regular
    /// What sets the cards inside apart from their page.
    @Entry var cardEdge: CardEdge = .none
}

extension EnvironmentValues {
    /// How far the rows inside a `RowsCard` inset their content from the card's edges, so a link
    /// row's pressed fill reaches the edges while its words line up with the other rows; nil
    /// outside one.
    @Entry var cardRowInset: Double? = nil
    /// The space above and below each row's words inside a `RowsCard`, the same in every row; none
    /// outside one, where rows are only as tall as a hit target.
    @Entry var cardRowPadding: Double = 0
    /// The least height of a `.cardRow`: a hit target, or none inside a `.linkRow`, whose own
    /// height is one.
    @Entry var cardRowMinHeight: Double = Tokens.Size.hitTarget
}

/// The corner radius of the card a view is drawn as, read by marks drawn over it from outside.
private struct CardCornerRadiusKey: PreferenceKey {
    static var defaultValue: Double? { nil }

    static func reduce(value: inout Double?, nextValue: () -> Double?) {
        value = value ?? nextValue()
    }
}

public extension View {
    /// Sets the size of the cards inside: how a kind lays out its art and words, and how far a
    /// card group box pads its content.
    func cardSize(_ size: CardSize) -> some View {
        environment(\.cardSize, size)
    }

    /// Sets what sets the cards inside apart from their page: nothing, a hairline, a shadow or both.
    func cardEdge(_ edge: CardEdge) -> some View {
        environment(\.cardEdge, edge)
    }
}

/// A state a card can be in besides plain: each shows in a symbol or words as well as color
/// (rule 42).
public enum CardState: String, CaseIterable, Identifiable, Sendable {
    case normal, loading, selected, disabled, error, offline
    public var id: String { rawValue }
}

public extension View {
    /// Shows a card's state through iOS's own values where it has one: loading is
    /// `.redacted(reason: .placeholder)`, which the card styles print in (rule 47); disabled is
    /// `.disabled(true)`, which they dim. Selected rings it in the tint with a check; error and
    /// offline dim its content and say so, error with Retry when `retry` is given. `message`
    /// replaces the state's own words.
    func cardState(_ state: CardState, message: Text? = nil, retry: (() -> Void)? = nil) -> some View {
        modifier(CardStateModifier(state: state, message: message, retry: retry))
    }

    /// A pin in the card's top corner while `isPinned`, for cards kept at the top of a page.
    func pinnedMark(_ isPinned: Bool) -> some View {
        modifier(PinnedMark(isPinned: isPinned))
    }

    /// In select mode, an empty circle on the card, or the tint's check and a ring once it's
    /// selected (rule 12; rule 42: the check, not only the color). The ring follows the corner of
    /// the card style inside.
    func selectionMark(isSelecting: Bool, isSelected: Bool) -> some View {
        modifier(SelectionMarkModifier(isSelecting: isSelecting, isSelected: isSelected))
    }
}

/// A small mark on a card: what kind of thing it is, its status, or a check.
public struct CardMark: Identifiable, Sendable {
    public enum Tone: Sendable { case neutral, accent, positive, caution }

    public let id: String
    public let title: Text
    public let systemImage: String
    public let tone: Tone

    public init(id: String, title: Text, systemImage: String, tone: Tone = .neutral) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.tone = tone
    }
}

/// A row of card marks: symbol and short word, colored by tone and never by color alone
/// (`docs/conventions/ui.md` rule 42).
public struct CardMarks: View {
    private let marks: [CardMark]
    public init(_ marks: [CardMark]) { self.marks = marks }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Tokens.Spacing.xs) { ForEach(marks) { mark($0, showsTitle: true) } }
            // The first mark is the one a card leads with, so it keeps its words longest.
            HStack(spacing: Tokens.Spacing.xs) { ForEach(marks) { mark($0, showsTitle: $0.id == marks.first?.id) } }
            HStack(spacing: Tokens.Spacing.xs) { ForEach(marks) { mark($0, showsTitle: false) } }
        }
    }

    private func mark(_ mark: CardMark, showsTitle: Bool) -> some View {
        // A status color as words on its own wash falls short of 4.5:1, so on a status mark the
        // symbol carries the color and the words stay primary (rule 41).
        let isStatus = mark.tone == .positive || mark.tone == .caution
        return Label { mark.title } icon: { Image(systemName: mark.systemImage) }
            .labelStyle(CapsuleLabelStyle(fill(mark.tone), size: .mini,
                                          tint: mark.tone == .neutral ? AnyShapeStyle(.secondary) : nil,
                                          tintsTitle: !isStatus, showsTitle: showsTitle))
    }

    private func fill(_ tone: CardMark.Tone) -> CapsuleLabelStyle.Fill {
        switch tone {
        case .neutral: .quiet
        case .accent: .accent
        case .positive: .tinted(Color(Tokens.Color.Status.success))
        case .caution: .tinted(Color(Tokens.Color.Status.warning))
        }
    }
}

/// A view drawn at a fixed size and scaled to fit the width it's given, keeping its proportions.
public struct ScaledPreview<Content: View>: View {
    private let canvas: CGSize
    private let content: Content

    public init(canvas: CGSize, @ViewBuilder content: () -> Content) {
        self.canvas = canvas
        self.content = content()
    }

    public var body: some View {
        Color.clear
            .aspectRatio(canvas.width / canvas.height, contentMode: .fit)
            .overlay(alignment: .topLeading) {
                GeometryReader { proxy in
                    content
                        .frame(width: canvas.width, height: canvas.height)
                        .scaleEffect(proxy.size.width / canvas.width, anchor: .topLeading)
                }
            }
            .clipped()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// A card that opens its page: a navigation link to `value` in the card button style, which the
/// page zooms out of (`zoomTransition(from:in:)` on the destination, with the same value and
/// namespace).
public struct CardLink<Value: Hashable, Label: View>: View {
    private let value: Value
    private let namespace: Namespace.ID
    private let label: Label

    public init(value: Value, zoomIn namespace: Namespace.ID, @ViewBuilder label: () -> Label) {
        self.value = value
        self.namespace = namespace
        self.label = label()
    }

    public var body: some View {
        NavigationLink(value: value) { label }
            .buttonStyle(.card)
            .zoomSource(id: value, in: namespace)
    }
}

// MARK: - Modifiers

extension View {
    /// The card both card styles draw: the page's `backgroundStyle` when it sets one, the grouped
    /// surface otherwise; clipped to its corners; its edge; and its loading and disabled looks.
    func cardBackground(cornerRadius: Double) -> some View {
        modifier(CardBackground(cornerRadius: cornerRadius))
    }
}

private struct CardBackground: ViewModifier {
    let cornerRadius: Double
    @Environment(\.cardEdge) private var edge
    @Environment(\.backgroundStyle) private var pageSurface
    @Environment(\.redactionReasons) private var redactionReasons
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.displayScale) private var displayScale

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        let isLoading = redactionReasons.contains(.placeholder)
        // A loading card is disabled too, so it can't be opened; it prints in rather than dims.
        let dims = !isEnabled && !isLoading
        content
            .background(pageSurface ?? AnyShapeStyle(Backdrop.groupedSurface), in: shape)
            .clipShape(shape)
            .printingPlaceholder(isLoading: isLoading, in: shape)
            .saturation(dims ? 0 : 1)
            .opacity(dims ? 0.45 : 1)
            .overlay {
                if edge.hasBorder { shape.strokeBorder(.separator, lineWidth: 1 / displayScale) }
            }
            // Outside the clip, so it falls beyond the card.
            .shadow(color: .black.opacity(edge.shadowOpacity), radius: edge == .none || edge == .border ? 0 : edge == .shadow ? 12 : 8,
                    y: edge == .shadow ? 4 : 2)
            .containerShape(shape)
            .preference(key: CardCornerRadiusKey.self, value: cornerRadius)
            .contentShape(shape)
            #if os(iOS) || os(visionOS)
            .contentShape(.contextMenuPreview, shape)
            .contentShape(.hoverEffect, shape)
            #endif
    }
}

private struct CardStateModifier: ViewModifier {
    let state: CardState
    let message: Text?
    let retry: (() -> Void)?

    // One structure for every state, so a card keeps its identity (and its state) when loading
    // ends or an error clears.
    func body(content: Content) -> some View {
        content
            .redacted(reason: state == .loading ? .placeholder : [])
            .disabled(state == .disabled)
            .accessibilityAddTraits(state == .disabled ? .isStaticText : [])
            .saturation(state == .offline ? 0 : 1)
            .opacity(state == .error ? 0.35 : state == .offline ? 0.6 : 1)
            .accessibilityHidden(state == .error)
            .overlay {
                if state == .error {
                    StateNotice(systemImage: "exclamationmark.triangle.fill", style: AnyShapeStyle(Tokens.Color.Status.warning),
                                words: message ?? Text("Couldn't Load", bundle: .module, comment: "A card whose content failed to load"),
                                retry: retry)
                }
            }
            .overlay(alignment: .topLeading) {
                if state == .offline {
                    Label {
                        (message ?? Text("Offline", bundle: .module, comment: "A card whose source can't be reached")).textRole(.caption)
                    } icon: {
                        Image(systemName: "wifi.slash")
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, Tokens.Spacing.s)
                    .padding(.vertical, Tokens.Spacing.xs)
                    .background(Backdrop.groupedSurface, in: .capsule)
                    .padding(Tokens.Spacing.m)
                    .accessibilityElement(children: .combine)
                }
            }
            .selectionMark(isSelecting: state == .selected, isSelected: state == .selected)
    }
}

/// What a card in trouble says over its dimmed content: a symbol, the words and Retry.
private struct StateNotice: View {
    let systemImage: String
    let style: AnyShapeStyle
    let words: Text
    let retry: (() -> Void)?

    var body: some View {
        VStack(spacing: Tokens.Spacing.s) {
            Image(systemName: systemImage).font(.title2).foregroundStyle(style).accessibilityHidden(true)
            words.textRole(.body).font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
            if let retry {
                Button(action: retry) {
                    Label { Text("Retry", bundle: .module, comment: "Tries loading a card again").textRole(.button) } icon: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .actionButton(.secondary)
            }
        }
        .padding(Tokens.Spacing.m)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct PinnedMark: ViewModifier {
    let isPinned: Bool
    @Environment(\.forgeMotion) private var motion

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .topTrailing) {
                if isPinned {
                    Image(systemName: "pin.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(Tokens.Spacing.xs + Tokens.Spacing.xxs)
                        .background(.tint, in: .circle)
                        .overlay { Circle().strokeBorder(Backdrop.groupedSurface, lineWidth: StyleMetrics.badgeGapWidth) }
                        .padding(Tokens.Spacing.m)
                        .transition(motion.transition(.scale.combined(with: .opacity)))
                        .accessibilityLabel(Text("Pinned", bundle: .module, comment: "A card kept at the top"))
                }
            }
            .paced(value: isPinned)
    }
}

private struct SelectionMarkModifier: ViewModifier {
    let isSelecting: Bool
    let isSelected: Bool
    @Environment(\.forgeMotion) private var motion

    func body(content: Content) -> some View {
        content
            .overlayPreferenceValue(CardCornerRadiusKey.self) { cornerRadius in
                if isSelecting && isSelected {
                    RoundedRectangle(cornerRadius: cornerRadius ?? Tokens.Radius.xl)
                        .strokeBorder(.tint, lineWidth: StyleMetrics.selectionWidth)
                        .accessibilityHidden(true)
                }
            }
            .overlay(alignment: .topTrailing) {
                if isSelecting {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .symbolRenderingMode(isSelected ? .palette : .monochrome)
                        .foregroundStyle(AnyShapeStyle(.white), isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.white))
                        .shadow(color: .black.opacity(0.35), radius: Tokens.Spacing.xxs)
                        .contentTransition(.symbolEffect(.replace))
                        .padding(Tokens.Spacing.m)
                        .transition(motion.transition(.scale.combined(with: .opacity)))
                        .accessibilityHidden(true)
                }
            }
            .accessibilityAddTraits(isSelecting && isSelected ? .isSelected : [])
            .paced(value: isSelecting)
    }
}
