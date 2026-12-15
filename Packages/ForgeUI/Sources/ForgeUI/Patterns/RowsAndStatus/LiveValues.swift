// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

// Live values (forge `docs/plans/polish/00-phase-0.md`, "Motion"): temperatures, times and
// progress roll in place, and rings fill smoothly. Each reads `\.forgeMotion`, so with motion
// reduced a new value lands at once (rule 39).

public extension View {
    /// Rolls the digits of this text in place when `value` changes, up or down with it, in
    /// tabular digits so nothing beside it jumps (rule 35). Put it on text showing `value`
    /// formatted any way: "42%", "215 °C", "1 h 12 min".
    func rollingNumber(_ value: Double) -> some View {
        modifier(RollingNumber(value: value))
    }
}

private struct RollingNumber: ViewModifier {
    let value: Double
    @Environment(\.forgeMotion) private var motion

    func body(content: Content) -> some View {
        content
            .monospacedDigit()
            .contentTransition(motion.reduced ? .identity : .numericText(value: value))
            .paced(.forge(duration: Tokens.Motion.Duration.slow), value: value)
    }
}

/// A ring that fills with progress, smoothly, around a label such as the percentage: iOS's own
/// `ProgressView`, drawn by `RingProgressViewStyle`, so it keeps the progress view's meaning
/// and accessibility. It's sized by its container; its stroke scales with Dynamic Type.
public struct ProgressRing<Label: View>: View {
    private let value: Double
    private let tint: Color?
    private let thickness: Double
    private let label: Label

    /// - Parameters:
    ///   - value: The fraction done, 0 to 1; values outside are clamped.
    ///   - tint: The fill; nil is the tint.
    ///   - thickness: The stroke at the default text size.
    public init(value: Double, tint: Color? = nil, thickness: Double = Tokens.Spacing.s,
                @ViewBuilder label: () -> Label) {
        self.value = min(max(value, 0), 1)
        self.tint = tint
        self.thickness = thickness
        self.label = label()
    }

    public var body: some View {
        ProgressView(value: value) {
            EmptyView()
        } currentValueLabel: {
            label
        }
        .progressViewStyle(.ring(tint: tint, thickness: thickness))
    }
}

public extension ProgressRing where Label == EmptyView {
    init(value: Double, tint: Color? = nil, thickness: Double = Tokens.Spacing.s) {
        self.init(value: value, tint: tint, thickness: thickness) { EmptyView() }
    }
}

/// A determinate `ProgressView` drawn as a ring around its current-value label, filling
/// smoothly with the motion policy; an indeterminate one is iOS's own spinner. The track is the
/// fill at low opacity; the stroke scales with Dynamic Type. VoiceOver reads the label, then the
/// fraction as a percentage.
public struct RingProgressViewStyle: ProgressViewStyle {
    var tint: Color?
    var thickness: Double

    public init(tint: Color? = nil, thickness: Double = Tokens.Spacing.s) {
        self.tint = tint
        self.thickness = thickness
    }

    public func makeBody(configuration: Configuration) -> some View {
        if let fraction = configuration.fractionCompleted {
            RingBody(fraction: min(max(fraction, 0), 1), tint: tint, thickness: thickness,
                     label: configuration.currentValueLabel)
        } else {
            ProgressView().progressViewStyle(.circular)
        }
    }
}

public extension ProgressViewStyle where Self == RingProgressViewStyle {
    /// A ring around the current-value label (`RingProgressViewStyle`).
    static func ring(tint: Color? = nil, thickness: Double = Tokens.Spacing.s) -> RingProgressViewStyle {
        RingProgressViewStyle(tint: tint, thickness: thickness)
    }
}

private struct RingBody<Inner: View>: View {
    let fraction: Double
    let tint: Color?
    let label: Inner
    @ScaledMetric(relativeTo: .body) private var thickness = Tokens.Spacing.s

    init(fraction: Double, tint: Color?, thickness: Double, label: Inner) {
        self.fraction = fraction
        self.tint = tint
        self.label = label
        _thickness = ScaledMetric(wrappedValue: thickness, relativeTo: .body)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(fill.opacity(0.18), lineWidth: thickness)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(fill, style: StrokeStyle(lineWidth: thickness, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .paced(.forge(duration: Tokens.Motion.Duration.slow), value: fraction)
            label
                .padding(thickness + Tokens.Spacing.xs)
        }
        .padding(thickness / 2)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(fraction, format: .percent.precision(.fractionLength(0))))
    }

    private var fill: Color { tint ?? .accentColor }
}

/// A thermometer filled to how near a heater is to its target, colored along the heat
/// scale (rule 32): steel when cold, ember at the target. The mercury is drawn to the fraction
/// with variable draw (`thermometer.medium` carries the draw layers; `thermometer.variable`
/// doesn't respond to a value), and eases to a new one with the motion policy.
public struct TemperatureSymbol: View {
    private let fraction: Double

    /// - Parameters:
    ///   - current: The heater's temperature now.
    ///   - target: What it's heating to; nil or 0 when it's off, which reads the current
    ///     temperature against `scale`.
    ///   - scale: The hottest the heater goes, for a heater that's off.
    public init(current: Double, target: Double?, scale: Double = 300) {
        let top = target.flatMap { $0 > 0 ? $0 : nil } ?? scale
        self.fraction = top > 0 ? min(max(current / top, 0), 1) : 0
    }

    public var body: some View {
        Image(systemName: "thermometer.medium", variableValue: fraction)
            .symbolVariableValueMode(.draw)
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(HeatScale.color(at: fraction))
            .paced(.forge(duration: Tokens.Motion.Duration.slow), value: fraction)
            .accessibilityHidden(true)
    }
}

public extension View {
    /// Plays a level-change haptic when `reached` turns true: a heater arriving at its target,
    /// a print reaching a milestone. Nothing plays when it turns false, or while it stays true.
    func targetReachedFeedback(_ reached: Bool, isEnabled: Bool = true) -> some View {
        sensoryFeedback(trigger: reached) { old, new in isEnabled && !old && new ? .levelChange : nil }
    }
}

#if DEBUG
private struct LiveValuesPreview: View {
    @State private var progress = 0.42
    @State private var nozzle = 184.0

    var body: some View {
        VStack(spacing: Tokens.Spacing.xl) {
            ProgressRing(value: progress) {
                Text(progress, format: .percent.precision(.fractionLength(0))).font(.title2.bold()).rollingNumber(progress)
            }
            .frame(width: 120, height: 120)
            HStack {
                TemperatureSymbol(current: nozzle, target: 215)
                Text(verbatim: "\(Int(nozzle)) °C").rollingNumber(nozzle)
            }
            .font(.title3)
            Button("Step") {
                progress = min(1, progress + 0.07)
                nozzle = min(215, nozzle + 9)
            }
        }
    }
}

#Preview("Live values") { LiveValuesPreview() }
#endif
