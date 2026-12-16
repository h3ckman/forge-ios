// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A button that acts only after a press and hold, for actions that can't be undone
/// (stopping a printer): a `Button` in `HoldToConfirmButtonStyle`, with its title and symbol as
/// the label. Two looks: `bar`, a capsule with a title that fills from the leading edge, and
/// `ring`, a symbol with a ring that closes, for toolbars. Spec: forge `design/components/hold-to-confirm-button.md`.
public struct HoldToConfirmButton: View {
    public typealias Style = HoldToConfirmButtonStyle.Look

    private let title: Text
    private let systemImage: String
    private let style: Style
    private let role: ButtonRole?
    private let hint: Text?
    private let duration: Double
    private let action: () -> Void

    /// - Parameters:
    ///   - role: `.destructive` tints it with the critical color; otherwise the tint.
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

    public var body: some View {
        Button(role: role, action: action) {
            Label { title } icon: { Image(systemName: systemImage) }
        }
        .buttonStyle(.holdToConfirm(style, hint: hint, duration: duration))
    }
}

#if DEBUG
private struct HoldToConfirmGallery: View {
    @State private var count = 0

    var body: some View {
        PreviewGallery {
            PreviewCell(title: "Bar: destructive, tint, disabled") {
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
