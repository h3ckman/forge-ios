// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Settings › Help › Help Pages: every help page in sections, searchable by title and text.
/// Rows push `SettingsRoute.helpPage`.
struct HelpPagesView: View {
    private let pages: [HelpPage]
    @State private var query = ""

    init(_ pages: [HelpPage] = HelpPage.all) { self.pages = pages }

    private var found: [HelpPage] {
        guard !query.isEmpty else { return pages }
        return pages.filter { $0.title.localizedCaseInsensitiveContains(query) || $0.markdown.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        List {
            if query.isEmpty {
                ForEach(HelpShelf.sections(pages), id: \.shelf) { section in
                    Section {
                        rows(section.pages)
                    } header: {
                        Text(section.shelf.title)
                    }
                }
            } else {
                rows(found)
            }
        }
        .navigationTitle("Help Pages")
        .searchable(text: $query, prompt: Text("Search Help"))
        .overlay {
            if pages.isEmpty {
                ContentUnavailableView("No Help Pages", systemImage: "book")
            } else if found.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .accessibilityIdentifier("help.pages")
    }

    private func rows(_ pages: [HelpPage]) -> some View {
        ForEach(pages) { page in
            NavigationLink(page.title, value: SettingsRoute.helpPage(page))
            .accessibilityIdentifier("help.pages.\(page.id)")
        }
    }
}

#if DEBUG
#Preview("Help Pages · compact") {
    NavigationStack { HelpPagesView(HelpPagesPreviewData.pages) }
}
#Preview("Help Pages · expanded") {
    NavigationStack { HelpPagesView(HelpPagesPreviewData.pages) }
        .environment(\.horizontalSizeClass, .regular)
}
#Preview("Help Pages · AX5") {
    NavigationStack { HelpPagesView(HelpPagesPreviewData.pages) }.dynamicTypeSize(.accessibility5)
}
#Preview("Help Pages · empty") {
    NavigationStack { HelpPagesView([]) }
}

private enum HelpPagesPreviewData {
    static let pages = [
        HelpPage(topic: .gettingStarted, markdown: "# Getting Started\nEach tab works on its own."),
        HelpPage(topic: .privacy, markdown: "# How Thingforge Handles Your Data\nIt stays on this device."),
        HelpPage(topic: .slicing, markdown: "# Slicing\nSlicing turns the plate into G-code."),
        HelpPage(topic: .printers, markdown: "# Printers\nThingforge connects to printers on your network."),
    ]
}
#endif
