// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A button that acts only after a press and hold, for actions that can't be undone
/// (stopping a printer). The fill grows while it's held; letting go early cancels; a heavy
/// haptic marks the moment it acts. Two looks: `bar`, a capsule with a title that fills
/// from the leading edge, and `ring`, a symbol with a ring that closes, for toolbars.
/// VoiceOver users get a named action instead of the hold. Spec: forge `design/components/hold-to-confirm-button.md`.
public struct HoldToConfirmButton: View {
    public enum Style: Sendable {
        /// A capsule with a symbol and title.
        case bar
        /// A symbol with a ring around it.
        case ring
    }

    private let title: Text
    private let systemImage: String
    private let style: Style
    private let role: ButtonRole?
    private let hint: Text?
    private let duration: Double
    private let action: () -> Void
    @State private var progress = 0.0
    @State private var fired = 0
    @Environment(\.isEnabled) private var isEnabled

    /// - Parameters:
    ///   - role: `.destructive` tints it with the critical color; otherwise the accent.
    ///   - hint: What holding does, for VoiceOver; defaults to a generic hint.
    ///   - duration: Seconds to hold; the motion token by default.
    public init(_ title: Text, systemImage: String, style: Style = .bar, role: ButtonRole? = nil, hint: Text? = nil,
                duration: Double = Tokens.Motion.Duration.holdToConfirm, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.style = style
        self.role = role
        self.hint = hint
        self.duration = duration
        self.action = action
    }

    private var tint: AdaptiveColor { role == .destructive ? Tokens.Color.Status.critical : Tokens.Color.accent }
    private var textTint: AdaptiveColor { role == .destructive ? Tokens.Color.Status.critical : Tokens.Color.accentText }

    public var body: some View {
        Group {
            switch style {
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
        .accessibilityElement()
        .accessibilityLabel(title)
        .accessibilityHint(hint ?? Text(String(localized: "Press and hold to confirm.", bundle: .module,
                                                comment: "Hold-to-confirm button: VoiceOver hint")))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: title) { fire() }
    }

    private func fire() {
        guard isEnabled else { return }
        fired += 1
        action()
        progress = 0
    }

    private var bar: some View {
        let label = Label { title } icon: { Image(systemName: systemImage) }
            .font(.forge(Tokens.Typography.headline))
            .padding(.horizontal, Tokens.Spacing.l)
            .frame(maxWidth: .infinity, minHeight: Tokens.Size.hitTarget)
        return ZStack {
            label
                .foregroundStyle(textTint)
                .background(tint.opacity(0.15), in: .capsule)
            label
                .foregroundStyle(Tokens.Color.onAccent)
                .background(tint, in: .capsule)
                .mask(alignment: .leading) {
                    Rectangle().scaleEffect(x: progress, y: 1, anchor: .leading)
                }
        }
        .contentShape(.capsule)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var ring: some View {
        Image(systemName: systemImage)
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

#if DEBUG
private struct HoldToConfirmGallery: View {
    @State private var count = 0

    var body: some View {
        PreviewGallery {
            PreviewCell(title: "Bar: destructive, accent, disabled") {
                VStack(spacing: Tokens.Spacing.m) {
                    HoldToConfirmButton(Text(verbatim: "Cancel print"), systemImage: "xmark.octagon", role: .destructive) { count += 1 }
                    HoldToConfirmButton(Text(verbatim: "Start print"), systemImage: "play.fill") { count += 1 }
                    HoldToConfirmButton(Text(verbatim: "Start print"), systemImage: "play.fill") {}.disabled(true)
                    Text(verbatim: "Confirmed \(count)×").font(.forge(Tokens.Typography.caption))
                }
            }
            PreviewCell(title: "Ring, as the emergency stop") {
                HoldToConfirmButton(Text(verbatim: "Emergency stop"), systemImage: "exclamationmark.octagon.fill",
                                    style: .ring, role: .destructive) { count += 1 }
            }
        }
    }
}

#Preview("Compact", traits: .fixedLayout(width: 393, height: 852)) { HoldToConfirmGallery() }
#Preview("Compact height", traits: .fixedLayout(width: 852, height: 393)) { HoldToConfirmGallery() }
#Preview("Medium", traits: .fixedLayout(width: 744, height: 1133)) { HoldToConfirmGallery() }
#Preview("Expanded", traits: .fixedLayout(width: 1180, height: 820)) { HoldToConfirmGallery() }
#Preview("Large", traits: .fixedLayout(width: 1366, height: 1024)) { HoldToConfirmGallery() }
#Preview("Large text", traits: .fixedLayout(width: 393, height: 852)) {
    HoldToConfirmGallery().environment(\.dynamicTypeSize, .accessibility3)
}
#endif
