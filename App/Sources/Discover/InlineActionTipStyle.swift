// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import TipKit

/// TipKit's tip with its buttons at their normal size under the text, instead of the default
/// full-width button, for a tip that sits in the page's content (Discover's sign-in card).
/// The parts and close button follow `TipView`'s own layout.
struct InlineActionTipStyle: TipViewStyle {
    func makeBody(configuration: Configuration) -> some View {
        InlineActionTip(configuration: configuration)
    }

    private struct InlineActionTip: View {
        let configuration: TipViewStyle.Configuration
        @Environment(\.dynamicTypeSize) private var typeSize

        var body: some View {
            HStack(alignment: .top) {
                // At accessibility sizes the image goes above the text, leaving it the width.
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                    : AnyLayout(HStackLayout(alignment: .top))
                layout {
                    image
                    text
                }
                closeButton
            }
            .padding()
        }

        @ViewBuilder private var image: some View {
            if let image = configuration.image {
                image
                    .font(.title2)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
            }
        }

        private var text: some View {
            VStack(alignment: .leading, spacing: 4) {
                configuration.title
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                if let message = configuration.message {
                    message
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !configuration.actions.isEmpty {
                    HStack {
                        ForEach(configuration.actions) { action in
                            Button(action: action.handler) { action.label() }
                                .buttonStyle(.bordered)
                        }
                    }
                    .padding(.top, 8)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }

        private var closeButton: some View {
            Button {
                configuration.tip.invalidate(reason: .tipClosed)
            } label: {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(8)
                    .background(.fill.tertiary, in: .circle)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Close"))
            .padding(.top, -8)
            .padding(.trailing, -8)
        }
    }
}
