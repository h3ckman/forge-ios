// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A chip, for the horizontal menu and filters anywhere: a `Toggle` drawn as a glass capsule, in the tint and semibold
/// while on, with a tinted capsule behind it. With one selected, that capsule is one shape that
/// slides from chip to chip (`matchedGeometryEffect`); filters each have their own and read as
/// toggles to VoiceOver.
public struct ChipToggleStyle: ToggleStyle {
    public enum Highlight {
        case sliding(Namespace.ID)
        case own
    }

    private let highlight: Highlight
    private let isFilter: Bool

    /// - Parameters:
    ///   - highlight: `.sliding(namespace)` for one choice among several, the highlight sliding
    ///     between chips; `.own` for filters, each chip with its own.
    ///   - isFilter: Filters read as toggles to VoiceOver; a single choice reads as selected.
    public init(highlight: Highlight = .own, isFilter: Bool = true) {
        self.highlight = highlight
        self.isFilter = isFilter
    }

    public func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            configuration.label
                .textRole(.button)
                .font(.subheadline.weight(configuration.isOn ? .semibold : .regular))
                .lineLimit(1)
                .padding(.horizontal, Tokens.Spacing.m)
                .padding(.vertical, Tokens.Spacing.s)
                .frame(minHeight: Tokens.Size.hitTarget)
                .background { capsule(configuration.isOn) }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .foregroundStyle(configuration.isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
        .glassEffect(.regular.interactive(), in: .capsule)
        .modifier(ChipTraits(isOn: configuration.isOn, isFilter: isFilter))
    }

    @ViewBuilder private func capsule(_ isOn: Bool) -> some View {
        if isOn {
            switch highlight {
            case .sliding(let namespace):
                Capsule()
                    .fill(.tint.opacity(StyleMetrics.tintWash))
                    .matchedGeometryEffect(id: "highlight", in: namespace)
            case .own:
                Capsule()
                    .fill(.tint.opacity(StyleMetrics.tintWash))
                    .transition(.opacity)
            }
        }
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

    var body: some View {
        styled
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .contentTransition(.symbolEffect(.replace))
            .sensoryFeedback(.selection, trigger: configuration.isOn)
            .toggleTraits(isOn: configuration.isOn)
    }

    @ViewBuilder private var styled: some View {
        if configuration.isOn {
            button.buttonStyle(.glassProminent)
        } else {
            button.buttonStyle(.glass)
        }
    }

    private var button: some View {
        Button { configuration.isOn.toggle() } label: {
            configuration.label
                .labelStyle(.iconOnly)
                .symbolVariant(configuration.isOn ? .fill : .none)
        }
    }
}
