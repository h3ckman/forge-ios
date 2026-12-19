// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A button's words, symbol and action, for the flows that draw their own buttons (What's New,
/// the welcome pager, the intro card): the flow decides its weight and place (rules 23 and 24).
public struct FlowAction {
    public let title: Text
    public let systemImage: String?
    public let action: () -> Void

    public init(_ title: Text, systemImage: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    /// The label: the symbol beside the words when there is one.
    @MainActor @ViewBuilder var label: some View {
        if let systemImage {
            Label { title.textRole(.button) } icon: { Image(systemName: systemImage) }
        } else {
            title.textRole(.button)
        }
    }
}

/// The button stack at the bottom of a flow: the main action filled and full width, and the
/// quieter one as text under it, "Not Now" (rules 23 and 24).
struct FlowButtons: View {
    let primary: FlowAction
    let secondary: FlowAction?
    var isPrimaryEnabled = true

    var body: some View {
        VStack(spacing: Tokens.Spacing.xs) {
            Button(action: primary.action) { primary.label }
                .actionButton(.primary, fillsWidth: true)
                .disabled(!isPrimaryEnabled)
                .keyboardShortcut(.defaultAction)
            if let secondary {
                Button(action: secondary.action) {
                    secondary.label
                        .frame(maxWidth: .infinity, minHeight: Tokens.Size.hitTarget)
                        .contentShape(.rect)
                }
                .buttonStyle(.borderless)
                .controlSize(.large)
            }
        }
        .padding(.horizontal, Tokens.Spacing.xl)
        .padding(.bottom, Tokens.Spacing.l)
        .frame(maxWidth: WhatsNewSheet.readableWidth)
    }
}
