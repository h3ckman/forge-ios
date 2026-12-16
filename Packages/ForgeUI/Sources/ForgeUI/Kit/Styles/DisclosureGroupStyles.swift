// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A disclosure group over a picture, drawn as Camera's top chevron in glass: the chevron and the row it opens share a
/// `GlassEffectContainer`, so the glass morphs rather than popping; with Reduce Motion the row
/// appears and leaves at once. The label is the chevron's accessibility label; the
/// content is a row of HUD toggles.
public struct GlassDisclosureGroupStyle: DisclosureGroupStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        GlassDisclosureBody(configuration: configuration)
    }
}

private struct GlassDisclosureBody: View {
    let configuration: DisclosureGroupStyleConfiguration
    @Namespace private var glass
    @Environment(\.forgeMotion) private var motion

    var body: some View {
        GlassEffectContainer(spacing: Tokens.Spacing.m) {
            VStack(spacing: Tokens.Spacing.s) {
                Button {
                    withAnimation(motion.resolveMovement(.forge(duration: Tokens.Motion.Duration.slow))) { configuration.isExpanded.toggle() }
                } label: {
                    Label { configuration.label } icon: { Image(systemName: configuration.isExpanded ? "chevron.up" : "chevron.down") }
                        .labelStyle(.iconOnly)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .glassEffectID("chevron", in: glass)
                .accessibilityValue(configuration.isExpanded ? Text("Expanded", bundle: .module, comment: "Capture disclosure: VoiceOver state")
                                                             : Text("Collapsed", bundle: .module, comment: "Capture disclosure: VoiceOver state"))
                if configuration.isExpanded {
                    HStack(spacing: Tokens.Spacing.s) { configuration.content }
                        .toggleStyle(.glass)
                        .glassEffectID("row", in: glass)
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .sensoryFeedback(.selection, trigger: configuration.isExpanded)
    }
}

public extension DisclosureGroupStyle where Self == GlassDisclosureGroupStyle {
    /// A glass chevron over a picture that opens a row of toggles: `.disclosureGroupStyle(.glass)`.
    static var glass: GlassDisclosureGroupStyle { GlassDisclosureGroupStyle() }
}
