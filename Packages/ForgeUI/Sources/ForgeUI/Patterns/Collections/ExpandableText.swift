// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A long description shown collapsed to a few lines, with More under it to read the rest, as
/// the App Store shows an app's description: for a model's page, a story's summary, release
/// notes. More appears only when the text is cut; with `less` it collapses again.
///
/// iOS has no control that truncates text and offers the rest (rule 49), so it's a `Text` with
/// a line limit and a borderless `Button`. It measures the text at full length beside the cut one
/// to know whether anything is hidden. VoiceOver reads the whole text at once; More stays a
/// button, 44 points tall, for Voice Control, Switch Control and Full Keyboard Access.
public struct ExpandableText: View {
    private let text: Text
    private let lineLimit: Int
    private let more: Text
    private let less: Text?
    @State private var isExpanded = false
    @State private var fullHeight: CGFloat = 0
    @State private var shownHeight: CGFloat = 0
    @Environment(\.forgeMotion) private var motion

    /// - Parameters:
    ///   - lineLimit: How many lines show while it's collapsed.
    ///   - more: The button's words for reading the rest: "More".
    ///   - less: The words for collapsing it again; nil keeps it open once opened.
    public init(_ text: Text, lineLimit: Int = 3, more: Text, less: Text? = nil) {
        self.text = text
        self.lineLimit = lineLimit
        self.more = more
        self.less = less
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            text.textRole(.body)
                .lineLimit(isExpanded ? nil : lineLimit)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { shownHeight = $0 }
                .background(alignment: .topLeading) {
                    text.textRole(.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .hidden()
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fullHeight = $0 }
                }
                .accessibilityLabel(text)
            if isTruncated || (isExpanded && less != nil) {
                Button {
                    withAnimation(motion.resolveMovement(.forge())) { isExpanded.toggle() }
                } label: {
                    (isExpanded ? (less ?? more) : more).fontWeight(.semibold)
                        .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.borderless)
            }
        }
    }

    /// Whether the collapsed text hides some of it; half a point of slack for rounding.
    private var isTruncated: Bool { !isExpanded && fullHeight > shownHeight + 0.5 }
}

#if DEBUG
#Preview("Expandable text") {
    VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
        ExpandableText(Text(verbatim: String(repeating: "A boat that prints in under an hour, with no supports. ", count: 8)),
                       more: Text(verbatim: "More"), less: Text(verbatim: "Less"))
        ExpandableText(Text(verbatim: "Short enough to show whole."), more: Text(verbatim: "More"))
    }
    .padding()
}
#endif
