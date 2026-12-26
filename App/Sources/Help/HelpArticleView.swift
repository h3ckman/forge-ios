// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// A help page, as Apple Support's article reader shows one: the title large at the top of
/// the text, headings, paragraphs and lists in the text styles, and lines kept to a readable
/// width by the scroll view's margins. A `forge-help://topic` link pushes that page. Push it
/// inside a navigation stack.
struct HelpArticleView: View {
    private let page: HelpPage
    @State private var linked: HelpPage?
    @State private var width: CGFloat = 0

    init(_ page: HelpPage) { self.page = page }

    /// The widest a line of the page runs, as Library's detail keeps it.
    private static let readableWidth: CGFloat = 680

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                Text(page.title)
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(HelpView.blocks(page.markdown).enumerated()), id: \.offset) { _, block in
                    view(for: block)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentMargins(.horizontal, max(Tokens.Spacing.l, (width - Self.readableWidth) / 2), for: .scrollContent)
        .contentMargins(.vertical, Tokens.Spacing.l, for: .scrollContent)
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
        .navigationTitle(page.title)
        .navigationBarTitleDisplayMode(.inline)
        .environment(\.openURL, OpenURLAction { url in
            guard url.scheme == "forge-help" else { return .systemAction }
            if let topic = url.host() { linked = HelpPage(HelpTopic(rawValue: topic)) }
            return .handled
        })
        .navigationDestination(item: $linked) { HelpArticleView($0) }
        .accessibilityIdentifier("help.page")
    }

    @ViewBuilder private func view(for block: HelpView.Block) -> some View {
        switch block {
        case .heading(let level, let text):
            Text(HelpView.inline(text))
                .font(level <= 2 ? .title2.bold() : .headline)
                .padding(.top, Tokens.Spacing.s)
                .accessibilityAddTraits(.isHeader)
        case .paragraph(let text):
            Text(HelpView.inline(text)).font(.body)
        case .item(let marker, let text):
            HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s) {
                HelpListMarkerView(marker: marker)
                Text(HelpView.inline(text))
            }
            .font(.body)
        }
    }
}

/// A list item's bullet or number, as wide as the widest a page has, so the items' text starts
/// at one line.
struct HelpListMarkerView: View {
    let marker: String

    var body: some View {
        Text(verbatim: "00.")
            .hidden()
            .overlay(alignment: .trailing) { Text(verbatim: marker).fixedSize() }
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("Help page · compact") {
    NavigationStack { HelpArticleView(HelpPage(topic: .gettingStarted, markdown: HelpArticlePreviewText.markdown)) }
}
#Preview("Help page · expanded") {
    NavigationStack { HelpArticleView(HelpPage(topic: .gettingStarted, markdown: HelpArticlePreviewText.markdown)) }
        .environment(\.horizontalSizeClass, .regular)
}
#Preview("Help page · AX5") {
    NavigationStack { HelpArticleView(HelpPage(topic: .gettingStarted, markdown: HelpArticlePreviewText.markdown)) }
        .dynamicTypeSize(.accessibility5)
}

private enum HelpArticlePreviewText {
    static let markdown = """
    # Getting Started
    Thingforge has five tabs. Each works on its own, so start with the one you need.

    ## Discover
    Find models to print, from Thingforge and the sites you like.

    - Search by name or by what it's for.
    - Save a model to **Library** to print it later.

    See [printers](forge-help://printers) to add one.
    """
}
#endif
