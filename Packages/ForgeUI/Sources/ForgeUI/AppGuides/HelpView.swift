// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A help page: headings, paragraphs, and lists from its Markdown, with inline styling and
/// links. `forge-help://topic` links open another page. Push it inside a navigation stack.
public struct HelpView: View {
    private let page: HelpPage
    @Environment(\.appGuides) private var guides
    @State private var linked: HelpPage?

    public init(_ page: HelpPage) { self.page = page }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                // The title as the page's first heading, so a long one wraps instead of being
                // cut off in the bar; the bar shows it small.
                Text(page.title)
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(Self.blocks(page.markdown).enumerated()), id: \.offset) { _, block in
                    view(for: block)
                }
            }
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(page.title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .environment(\.openURL, OpenURLAction { url in
            guard url.scheme == "forge-help" else { return .systemAction }
            if let topic = url.host(), let page = guides?.helpPage(topic) { linked = page }
            return .handled
        })
        .navigationDestination(item: $linked) { HelpView($0) }
    }

    @ViewBuilder private func view(for block: Block) -> some View {
        switch block {
        case .heading(let level, let text):
            Text(Self.inline(text))
                .font(.forge(level <= 2 ? Tokens.Typography.title : Tokens.Typography.headline))
                .padding(.top, Tokens.Spacing.s)
                .accessibilityAddTraits(.isHeader)
        case .paragraph(let text):
            Text(Self.inline(text)).font(.forge(Tokens.Typography.body))
        case .item(let marker, let text):
            HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s) {
                Text(verbatim: marker).foregroundStyle(Tokens.Color.Text.secondary).accessibilityHidden(true)
                Text(Self.inline(text))
            }
            .font(.forge(Tokens.Typography.body))
        }
    }

    // MARK: Markdown

    enum Block: Hashable {
        case heading(Int, String)
        case paragraph(String)
        /// A list item with its marker ("•", "1.").
        case item(String, String)
    }

    /// The page's blocks. The first top-level heading is the page title, shown in the bar.
    nonisolated static func blocks(_ markdown: String) -> [Block] {
        var blocks: [Block] = []
        var paragraph: [String] = []
        var skippedTitle = false
        func flush() {
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: " "))) }
            paragraph = []
        }
        for raw in markdown.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { flush(); continue }
            if let hashes = line.firstIndex(where: { $0 != "#" }), hashes > line.startIndex, line[hashes] == " " {
                flush()
                let level = line.distance(from: line.startIndex, to: hashes)
                if level == 1 && !skippedTitle { skippedTitle = true; continue }
                blocks.append(.heading(level, String(line[hashes...]).trimmingCharacters(in: .whitespaces)))
            } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
                flush()
                blocks.append(.item("•", String(line.dropFirst(2))))
            } else if let dot = line.firstIndex(of: "."), dot > line.startIndex, line[..<dot].allSatisfy(\.isNumber),
                      line[line.index(after: dot)...].hasPrefix(" ") {
                flush()
                blocks.append(.item(String(line[...dot]), String(line[line.index(dot, offsetBy: 2)...])))
            } else {
                paragraph.append(line)
            }
        }
        flush()
        return blocks
    }

    nonisolated static func inline(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
    }
}

/// Every help page, searchable. Settings › Help, and later the Search tab and Spotlight.
///
/// Rows push their page with a view link rather than a value link: the library is itself
/// pushed by a view link from a `Form`, and a `navigationDestination(for:)` declared in a
/// view pushed that way isn't registered with the stack, so value rows would push nothing.
public struct HelpLibraryView: View {
    private let pages: [HelpPage]
    @State private var query = ""

    public init(_ pages: [HelpPage]) { self.pages = pages.sorted { $0.title < $1.title } }

    private var shown: [HelpPage] {
        guard !query.isEmpty else { return pages }
        return pages.filter { $0.title.localizedCaseInsensitiveContains(query) || $0.markdown.localizedCaseInsensitiveContains(query) }
    }

    public var body: some View {
        List(shown) { page in
            NavigationLink(page.title) { HelpView(page) }
        }
        .navigationTitle(String(localized: "Help", bundle: .module, comment: "Help pages: title"))
        .searchable(text: $query)
        .overlay {
            if shown.isEmpty {
                if query.isEmpty {
                    ContentUnavailableView(String(localized: "No help pages yet", bundle: .module, comment: "Help pages: empty"),
                                           systemImage: "book")
                } else {
                    ContentUnavailableView.search(text: query)
                }
            }
        }
    }
}
