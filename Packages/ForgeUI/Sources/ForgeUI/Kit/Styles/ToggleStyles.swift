// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A chip, for the horizontal menu and filters anywhere: a `Toggle` drawn as a glass capsule,
/// tinted and semibold while on, its words primary. A filter shows it's on with the glass's own
/// tint and reads as a toggle to VoiceOver. One choice among several has a tinted capsule that slides from chip to
/// chip (`matchedGeometryEffect`), since a glass tint can't move between shapes; with Reduce
/// Motion it fades onto the new chip instead.
public struct ChipToggleStyle: ToggleStyle {
    public enum Highlight {
        case sliding(Namespace.ID)
        case own
    }

    private let highlight: Highlight
    private let isFilter: Bool

    /// - Parameters:
    ///   - highlight: `.sliding(namespace)` for one choice among several, the highlight sliding
    ///     between chips; `.own` for filters, each chip tinting its own glass.
    ///   - isFilter: Filters read as toggles to VoiceOver; a single choice reads as selected.
    public init(highlight: Highlight = .own, isFilter: Bool = true) {
        self.highlight = highlight
        self.isFilter = isFilter
    }

    public func makeBody(configuration: Configuration) -> some View {
        Chip(configuration: configuration, highlight: highlight, isFilter: isFilter)
    }
}

public extension ToggleStyle where Self == ChipToggleStyle {
    /// A filter chip with its own highlight: `.toggleStyle(.chip)`.
    static var chip: ChipToggleStyle { ChipToggleStyle() }

    /// One choice among several, its highlight sliding from chip to chip in `namespace`.
    static func chip(sliding namespace: Namespace.ID) -> ChipToggleStyle {
        ChipToggleStyle(highlight: .sliding(namespace), isFilter: false)
    }
}

private struct Chip: View {
    let configuration: ToggleStyleConfiguration
    let highlight: ChipToggleStyle.Highlight
    let isFilter: Bool
    @Environment(\.tintColor) private var tintColor
    @Environment(\.forgeMotion) private var motion
    /// Matching in a namespace of the chip's own pairs it with nothing, so the capsule fades
    /// instead of sliding, without changing the view's structure.
    @Namespace private var unmatched

    private var tintsGlass: Bool {
        if case .own = highlight { configuration.isOn } else { false }
    }

    var body: some View {
        Button { configuration.isOn.toggle() } label: {
            configuration.label
                .textRole(.button)
                .font(.subheadline.weight(configuration.isOn ? .semibold : .regular))
                .lineLimit(1)
                .padding(.horizontal, Tokens.Spacing.m)
                .padding(.vertical, Tokens.Spacing.s)
                .frame(minHeight: Tokens.Size.hitTarget)
                .background { slidingHighlight }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        // The capsule carries the accent and the words stay primary, as a selected segment's do:
        // the accent's words on its own wash fall short of 4.5:1.
        .foregroundStyle(.primary)
        .glassEffect(tintsGlass ? .regular.tint(tintColor.opacity(StyleMetrics.tintWash)).interactive() : .regular.interactive(),
                     in: .capsule)
        .modifier(ChipTraits(isOn: configuration.isOn, isFilter: isFilter))
    }

    @ViewBuilder private var slidingHighlight: some View {
        if case .sliding(let namespace) = highlight, configuration.isOn {
            Capsule()
                .fill(.tint.opacity(StyleMetrics.tintWash))
                .matchedGeometryEffect(id: "highlight", in: motion.reduced ? unmatched : namespace)
                .transition(.opacity)
        }
    }
}

private struct ChipTraits: ViewModifier {
    let isOn: Bool
    let isFilter: Bool

    func body(content: Content) -> some View {
        if isFilter { content.toggleTraits(isOn: isOn) } else { content.accessibilityAddTraits(isOn ? .isSelected : []) }
    }
}

public extension View {
    /// What a custom `ToggleStyle` drawn as a button tells VoiceOver: it's a toggle, and whether
    /// it's on. iOS's own toggle styles say this by themselves; one drawn from a `Button` has to
    /// say it, the same way in every style (rule 49).
    func toggleTraits(isOn: Bool) -> some View {
        accessibilityAddTraits(.isToggle)
            .accessibilityValue(isOn ? Text("On", bundle: .module, comment: "A toggle's state, for VoiceOver")
                                     : Text("Off", bundle: .module, comment: "A toggle's state, for VoiceOver"))
    }
}

/// A toggle in a camera's or a picture's HUD (flash, grid, units): iOS's own glass button, a circle
/// with the symbol only, prominent glass and the filled symbol while it's on. It reads to
/// VoiceOver as a toggle and taps the selection haptic as it changes.
public struct GlassToggleStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        GlassToggle(configuration: configuration)
    }
}

public extension ToggleStyle where Self == GlassToggleStyle {
    /// A HUD toggle in iOS's glass: `.toggleStyle(.glass)`.
    static var glass: GlassToggleStyle { GlassToggleStyle() }
}

private struct GlassToggle: View {
    let configuration: ToggleStyleConfiguration
    @Environment(\.tintColor) private var tintColor

    var body: some View {
        Toggle(configuration)
            .toggleStyle(.button)
            .labelStyle(.iconOnly)
            .symbolVariant(configuration.isOn ? .fill : .none)
            .buttonStyle(.glass(configuration.isOn ? .regular.tint(tintColor).interactive() : .regular.interactive()))
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .contentTransition(.symbolEffect(.replace))
            .sensoryFeedback(.selection, trigger: configuration.isOn)
    }
}
