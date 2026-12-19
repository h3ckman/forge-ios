// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A ring that fills with a value around its current-value label: iOS's own `ProgressView` or
/// `Gauge`, drawn as a ring (rule 49). Both styles draw the same `RingDrawing`, so a print's
/// progress, the shutter's series and a countdown are one look. The fill eases to a new value
/// with the motion policy; the track is the fill, faint.
struct RingDrawing<Label: View>: View {
    let fraction: Double
    let tint: Color?
    let lineWidth: Double
    let showsTrack: Bool
    let label: Label

    var body: some View {
        ZStack {
            if showsTrack {
                Circle().stroke(fill.opacity(StyleMetrics.ringTrack), lineWidth: lineWidth)
            }
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(fill, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .paced(.forge(duration: Tokens.Motion.Duration.slow), value: fraction)
            label
                .padding(lineWidth + Tokens.Spacing.xs)
        }
        .padding(lineWidth / 2)
    }

    private var fill: AnyShapeStyle { tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.tint) }
}

/// A determinate `ProgressView` as a ring around its current-value label; an indeterminate one is
/// iOS's own spinner. The label isn't drawn; VoiceOver reads it, the current-value label, then
/// the fraction as a percentage.
public struct RingProgressViewStyle: ProgressViewStyle {
    private let tint: Color?
    private let lineWidth: Double
    private let showsTrack: Bool

    /// - Parameters:
    ///   - tint: The fill; nil draws with the environment's tint (`.tint(_:)`), as iOS's styles do.
    ///   - lineWidth: The stroke, as drawn (scale it with `@ScaledMetric` before passing it).
    ///   - track: Whether the unfilled part shows, faintly.
    public init(tint: Color? = nil, lineWidth: Double = StyleMetrics.ringWidth, track: Bool = true) {
        self.tint = tint
        self.lineWidth = lineWidth
        self.showsTrack = track
    }

    public func makeBody(configuration: Configuration) -> some View {
        if let fraction = configuration.fractionCompleted {
            RingDrawing(fraction: min(max(fraction, 0), 1), tint: tint, lineWidth: lineWidth, showsTrack: showsTrack,
                        label: configuration.currentValueLabel)
                .accessibilityElement(children: .combine)
                .accessibilityLabel { label in
                    configuration.label
                    label
                }
                .accessibilityValue(Text(fraction, format: .percent.precision(.fractionLength(0))))
        } else {
            // The spinner keeps the caller's label for VoiceOver, which `labelsHidden()` drops.
            ProgressView(configuration)
                .progressViewStyle(.circular)
                .labelsHidden()
                .accessibilityLabel { label in
                    configuration.label
                    label
                }
        }
    }
}

public extension ProgressViewStyle where Self == RingProgressViewStyle {
    /// A ring around the current-value label: `.progressViewStyle(.ring)`.
    static var ring: RingProgressViewStyle { RingProgressViewStyle() }

    /// A ring with its own color, stroke or no track: `.progressViewStyle(.ring(tint: .white, track: false))`.
    static func ring(tint: Color? = nil, lineWidth: Double = StyleMetrics.ringWidth, track: Bool = true) -> RingProgressViewStyle {
        RingProgressViewStyle(tint: tint, lineWidth: lineWidth, track: track)
    }
}

/// A `Gauge` as a ring around its current-value label, such as a countdown: the same drawing as
/// `RingProgressViewStyle`. The current-value label keeps the caller's font; the label isn't
/// drawn, and VoiceOver reads it first.
public struct RingGaugeStyle: GaugeStyle {
    private let tint: Color?
    private let lineWidth: Double
    private let showsTrack: Bool

    public init(tint: Color? = nil, lineWidth: Double = StyleMetrics.ringWidth, track: Bool = true) {
        self.tint = tint
        self.lineWidth = lineWidth
        self.showsTrack = track
    }

    public func makeBody(configuration: Configuration) -> some View {
        RingDrawing(fraction: configuration.value, tint: tint, lineWidth: lineWidth, showsTrack: showsTrack,
                    label: configuration.currentValueLabel.textRole(.number).monospacedDigit())
            .accessibilityElement(children: .combine)
            .accessibilityLabel { label in
                configuration.label
                label
            }
    }
}

public extension GaugeStyle where Self == RingGaugeStyle {
    /// A ring around the current-value label: `.gaugeStyle(.ring)`.
    static var ring: RingGaugeStyle { RingGaugeStyle() }

    /// A ring with its own color, stroke or no track.
    static func ring(tint: Color? = nil, lineWidth: Double = StyleMetrics.ringWidth, track: Bool = true) -> RingGaugeStyle {
        RingGaugeStyle(tint: tint, lineWidth: lineWidth, track: track)
    }
}
