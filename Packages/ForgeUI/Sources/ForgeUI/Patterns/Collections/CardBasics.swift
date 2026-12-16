// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

// What every content card shares: its sizes, its solid surface, its states (loading, selected,
// disabled, error, offline), the pinned mark, and the link that zooms it into its page. Cards
// are solid; glass stays on the control layer (`docs/ui-rules.md` rule 33).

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
        case .compact: "Compact"
        case .regular: "Regular"
        case .large: "Large"
        case .wide: "Wide"
        case .fullBleed: "Full Bleed"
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

    /// The lines a card's title may take at this size.
    var titleLines: Int { self == .compact ? 1 : 2 }
}

/// A state a card can be in besides plain: each shows in a symbol or words as well as color
/// (rule 42).
public enum CardState: String, CaseIterable, Identifiable, Sendable {
    case normal, loading, selected, disabled, error, offline
    public var id: String { rawValue }
}

public extension View {
    /// The solid card a content card sits on: the system's grouped surface with concentric
    /// corners, so art inside clipped to `ConcentricRectangle()` follows the card's curve.
    func cardSurface(padding: CGFloat = Tokens.Spacing.s) -> some View {
        modifier(CardSurface(padding: padding))
    }

    /// Shows a card's state. Loading prints the card's own shapes in (rule 47); selected rings
    /// it in the tint with a check; disabled dims it; error and offline dim its content and say
    /// so, error with Retry when `retry` is given. `message` replaces the state's own words.
    func cardState(_ state: CardState, message: Text? = nil, retry: (() -> Void)? = nil) -> some View {
        modifier(CardStateModifier(state: state, message: message, retry: retry))
    }

    /// A pin in the card's top corner while `isPinned`, for cards kept at the top of a page.
    func pinnedMark(_ isPinned: Bool) -> some View {
        modifier(PinnedMark(isPinned: isPinned))
    }

    /// In select mode, an empty circle on the card, or the tint's check and a ring once it's
    /// selected (rule 12; rule 42: the check, not only the color).
    func selectionMark(isSelecting: Bool, isSelected: Bool) -> some View {
        modifier(SelectionMarkModifier(isSelecting: isSelecting, isSelected: isSelected))
    }
}

/// A card that opens its page: a navigation link to `value` that the page zooms out of
/// (`zoomTransition(from:in:)` on the destination, with the same value and namespace).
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
            .buttonStyle(.plain)
            .zoomSource(id: value, in: namespace)
    }
}

// MARK: - Modifiers

private struct CardSurface: ViewModifier {
    let padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            .containerShape(.rect(cornerRadius: Tokens.Radius.xl))
            .contentShape(.rect(cornerRadius: Tokens.Radius.xl))
    }
}

private struct CardStateModifier: ViewModifier {
    let state: CardState
    let message: Text?
    let retry: (() -> Void)?

    func body(content: Content) -> some View {
        switch state {
        case .normal:
            content
        case .loading:
            content.printingPlaceholder(isLoading: true, in: .rect(cornerRadius: Tokens.Radius.xl))
        case .selected:
            content.selectionMark(isSelecting: true, isSelected: true)
        case .disabled:
            content
                .saturation(0)
                .opacity(0.45)
                .disabled(true)
                .accessibilityAddTraits(.isStaticText)
        case .error:
            content
                .opacity(0.35)
                .accessibilityHidden(true)
                .overlay {
                    StateNotice(systemImage: "exclamationmark.triangle.fill", style: AnyShapeStyle(Tokens.Color.Status.warning),
                                words: message ?? Text("Couldn't Load", bundle: .module, comment: "A card whose content failed to load"),
                                retry: retry)
                }
        case .offline:
            content
                .saturation(0)
                .opacity(0.6)
                .overlay(alignment: .topLeading) {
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
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityLabel(Text("Pinned", bundle: .module, comment: "A card kept at the top"))
                }
            }
            .paced(value: isPinned)
    }
}

private struct SelectionMarkModifier: ViewModifier {
    let isSelecting: Bool
    let isSelected: Bool

    func body(content: Content) -> some View {
        content
            .overlay {
                if isSelecting && isSelected {
                    RoundedRectangle(cornerRadius: Tokens.Radius.xl)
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
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityHidden(true)
                }
            }
            .accessibilityAddTraits(isSelecting && isSelected ? .isSelected : [])
            .paced(value: isSelecting)
    }
}
