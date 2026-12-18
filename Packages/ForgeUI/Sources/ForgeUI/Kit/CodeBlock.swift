// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Code in a solid well, scrolling sideways rather than wrapping, with a Copy button.
public struct CodeBlock: View {
    private let code: String
    private let copyTitle: Text
    private let copiedTitle: Text
    @State private var copied = 0

    public init(_ code: String, copyTitle: Text, copiedTitle: Text) {
        self.code = code
        self.copyTitle = copyTitle
        self.copiedTitle = copiedTitle
    }

    public var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            ScrollView(.horizontal) {
                Text(verbatim: code)
                    .textRole(.number)
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
                    .fixedSize()
                    .padding(Tokens.Spacing.m)
            }
            .scrollIndicators(.hidden)
            // It scrolls sideways only, so a bar above it never blurs its first line.
            .scrollEdgeEffectHidden(true, for: .vertical)
            .frame(maxWidth: .infinity, alignment: .leading)
            // Code reads left to right in every language, as Xcode shows it. In a right-to-left
            // layout a sideways scroll view of code with an empty line gets a NaN offset and
            // UIKit stops the app (h3ckman/forge-ios#260).
            .environment(\.layoutDirection, .leftToRight)
            Button {
                #if canImport(UIKit)
                UIPasteboard.general.string = code
                #elseif canImport(AppKit)
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(code, forType: .string)
                #endif
                copied += 1
            } label: {
                Label { (copied > 0 ? copiedTitle : copyTitle).textRole(.button) } icon: {
                    Image(systemName: copied > 0 ? "checkmark" : "doc.on.doc")
                        .contentTransition(.symbolEffect(.replace))
                }
                .font(.subheadline)
                .frame(minHeight: Tokens.Size.hitTarget)
                .contentShape(.rect)
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, Tokens.Spacing.m)
        }
        .background(Backdrop.groupedBackground, in: .rect(cornerRadius: Tokens.Radius.l))
        .sensoryFeedback(.success, trigger: copied)
    }
}
