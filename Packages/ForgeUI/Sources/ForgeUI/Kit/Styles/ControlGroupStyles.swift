// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A control group as one interactive glass capsule, its buttons plain and shown as symbols at
/// least 44 points across. Like iOS's own bars, it keeps its size: the symbols grow no further
/// than the first accessibility size, and a long press shows the large content viewer.
public struct GlassControlGroupStyle: ControlGroupStyle {
    private let axis: Axis

    public init(axis: Axis = .horizontal) { self.axis = axis }

    public func makeBody(configuration: Configuration) -> some View {
        let stack = axis == .vertical ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return stack { configuration.content }
            .labelStyle(HitTargetIconLabelStyle())
            .buttonStyle(.plain)
            .padding(Tokens.Spacing.xxs)
            .glassEffect(.regular.interactive(), in: .capsule)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

public extension ControlGroupStyle where Self == GlassControlGroupStyle {
    /// A control group as one glass capsule: `.controlGroupStyle(.glass)`.
    static var glass: GlassControlGroupStyle { GlassControlGroupStyle() }

    /// The glass capsule, laid out along `axis`.
    static func glass(axis: Axis) -> GlassControlGroupStyle { GlassControlGroupStyle(axis: axis) }
}

/// `.iconOnly` in a 44-point square, so a plain button keeps its target and its label for VoiceOver.
private struct HitTargetIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        Label(configuration)
            .labelStyle(.iconOnly)
            .font(.body.weight(.medium))
            .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
            .contentShape(.rect)
            .accessibilityShowsLargeContentViewer { Label(configuration).labelStyle(.titleAndIcon) }
    }
}
