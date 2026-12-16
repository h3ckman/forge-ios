// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A big number with its label over it, for the few figures a card or snippet leads with (time,
/// grams, layers). A `LabeledContentStyle`, so each figure is a `LabeledContent` that VoiceOver
/// reads as one.
public struct MetricLabeledContentStyle: LabeledContentStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            configuration.label
                .font(.caption)
                .foregroundStyle(.secondary)
            configuration.content
                .textRole(.number)
                .font(.title2.weight(.semibold))
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

public extension LabeledContentStyle where Self == MetricLabeledContentStyle {
    /// A big figure under its label: `.labeledContentStyle(.metric)`.
    static var metric: MetricLabeledContentStyle { MetricLabeledContentStyle() }
}

/// iOS's `LabeledContent`, drawn as a metric chip: a small rounded tile on the tertiary fill,
/// its label over its content, or beside it (`side`) when the content is a dial. VoiceOver reads
/// a chip as one, and a side chip stacks at the accessibility text sizes (rule 44).
public struct MetricChipLabeledContentStyle: LabeledContentStyle {
    private let side: Bool

    public init(side: Bool = false) { self.side = side }

    public func makeBody(configuration: Configuration) -> some View {
        MetricChipBody(configuration: configuration, side: side)
    }
}

private struct MetricChipBody: View {
    let configuration: LabeledContentStyleConfiguration
    let side: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = side && !typeSize.isAccessibilitySize
            ? AnyLayout(HStackLayout(spacing: Tokens.Spacing.s))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.xxs))
        layout {
            configuration.label
            configuration.content
        }
        .padding(.horizontal, Tokens.Spacing.m)
        .padding(.vertical, Tokens.Spacing.s)
        .frame(minHeight: Tokens.Size.hitTarget, alignment: .leading)
        .background(.fill.tertiary, in: .rect(cornerRadius: Tokens.Radius.l))
        .accessibilityElement(children: .combine)
    }
}

public extension LabeledContentStyle where Self == MetricChipLabeledContentStyle {
    /// A metric chip: `.labeledContentStyle(.metricChip)`, or `.metricChip(side: true)` beside a dial.
    static var metricChip: MetricChipLabeledContentStyle { MetricChipLabeledContentStyle() }
    static func metricChip(side: Bool) -> MetricChipLabeledContentStyle { MetricChipLabeledContentStyle(side: side) }
}
