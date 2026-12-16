// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A button that acts only after a press and hold, for actions that can't be undone (stopping a
/// printer). The fill grows while it's held; letting go early cancels; a heavy haptic marks the
/// moment it acts. A primitive style (rule 49), because the hold replaces the button's tap, which
/// a plain `ButtonStyle` can't do; the button keeps its action, role and label, and VoiceOver
/// activates it directly. Spec: forge `design/components/hold-to-confirm-button.md`.
///
/// `.destructive` draws in the critical color, any other role in the tint. The bar fills its
/// width unless `.buttonSizing(.fitted)` asks it to fit its label.
///
/// ```swift
/// Button(role: .destructive, action: stop) {
///     Label("Emergency Stop", systemImage: "exclamationmark.octagon.fill")
/// }
/// .buttonStyle(.holdToConfirm(.ring))
/// ```
public struct HoldToConfirmButtonStyle: PrimitiveButtonStyle {
    public enum Look: Sendable {
        /// A capsule with the label's symbol and title, filling from the leading edge.
        case bar
        /// The label's symbol with a ring that closes around it, for toolbars.
        case ring
    }

    private let look: Look
    private let hint: Text?
    private let duration: Double

    /// - Parameters:
    ///   - hint: What holding does, for VoiceOver; defaults to a generic hint.
    ///   - duration: Seconds to hold; the motion token by default.
    public init(_ look: Look = .bar, hint: Text? = nil, duration: Double = Tokens.Motion.Duration.holdToConfirm) {
        self.look = look
        self.hint = hint
        self.duration = duration
    }

    public func makeBody(configuration: Configuration) -> some View {
        HoldToConfirmFace(configuration: configuration, look: look, hint: hint, duration: duration)
    }
}

public extension PrimitiveButtonStyle where Self == HoldToConfirmButtonStyle {
    /// A button that acts after a press and hold (`HoldToConfirmButtonStyle`).
    static func holdToConfirm(_ look: HoldToConfirmButtonStyle.Look = .bar, hint: Text? = nil,
                              duration: Double = Tokens.Motion.Duration.holdToConfirm) -> HoldToConfirmButtonStyle {
        HoldToConfirmButtonStyle(look, hint: hint, duration: duration)
    }
}

private struct HoldToConfirmFace: View {
    let configuration: PrimitiveButtonStyleConfiguration
    let look: HoldToConfirmButtonStyle.Look
    let hint: Text?
    let duration: Double
    @State private var progress = 0.0
    @State private var fired = 0
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.buttonSizing) private var sizing

    private var tint: AnyShapeStyle {
        configuration.role == .destructive ? AnyShapeStyle(Tokens.Color.Status.critical) : AnyShapeStyle(.tint)
    }

    var body: some View {
        Group {
            switch look {
            case .bar: bar
            case .ring: ring
            }
        }
        .opacity(isEnabled ? 1 : 0.4)
        .onLongPressGesture(minimumDuration: duration) {
            fire()
        } onPressingChanged: { pressing in
            withAnimation(pressing ? .linear(duration: duration) : .forge(duration: Tokens.Motion.Duration.quick)) {
                progress = pressing ? 1 : 0
            }
        }
        .sensoryFeedback(.impact(weight: .heavy), trigger: fired)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(hint ?? Text(String(localized: "Press and hold to confirm.", bundle: .module,
                                                comment: "Hold-to-confirm button: VoiceOver hint")))
        .accessibilityAction { fire() }
    }

    private func fire() {
        guard isEnabled else { return }
        fired += 1
        configuration.trigger()
        progress = 0
    }

    private var bar: some View {
        let label = configuration.label
            .font(.forge(Tokens.Typography.headline))
            .padding(.horizontal, Tokens.Spacing.l)
            .frame(maxWidth: sizing == .fitted ? nil : .infinity, minHeight: Tokens.Size.hitTarget)
        return ZStack {
            label
                .foregroundStyle(tint)
                .background(tint.opacity(0.15), in: .capsule)
            // White on the fill, as the system's prominent buttons draw their label on the tint.
            label
                .foregroundStyle(.white)
                .background(tint, in: .capsule)
                .mask(alignment: .leading) {
                    Rectangle().scaleEffect(x: progress, y: 1, anchor: .leading)
                }
                .accessibilityHidden(true)
        }
        .contentShape(.capsule)
        .fixedSize(horizontal: sizing == .fitted, vertical: true)
    }

    private var ring: some View {
        configuration.label
            .labelStyle(.iconOnly)
            .font(.title3)
            .foregroundStyle(tint)
            .padding(Tokens.Spacing.xs)
            .overlay {
                Circle().trim(from: 0, to: progress)
                    .stroke(tint, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
            .contentShape(.circle)
    }
}
