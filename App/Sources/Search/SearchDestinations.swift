// SPDX-License-Identifier: AGPL-3.0-only
import PrinterKit
import SwiftUI

/// Search's own pages, pushed by `SearchRoute`: the printer's Files, Macros and History, a help
/// page, and every recent search. A route can't carry the printer's loaders, so each list reads
/// the selected printer when it's pushed.
struct SearchDestinations: ViewModifier {
    @Binding var text: String
    let sites: DiscoverSites
    let projects: ProjectsStore
    let printers: PrinterLibrary
    /// Previews' and tests' printer; `nil` reads the selected one.
    var printer: SearchBrowseState.Printer?
    @Environment(PrinterStore.self) private var store: PrinterStore?

    func body(content: Content) -> some View {
        content.navigationDestination(for: SearchRoute.self) { route in
            switch route {
            case .printerFiles(let matching):
                if let printer = selectedPrinter { PrinterFilesListView(printer: printer, matching: matching) }
            case .printerMacros:
                if let printer = selectedPrinter { PrinterMacrosListView(printer: printer) }
            case .printerHistory:
                if let printer = selectedPrinter { PrinterHistoryListView(printer: printer) }
            case .help(let topic):
                if let page = HelpPage(topic) { HelpArticleView(page) }
            case .recentSearches:
                SearchRecentsListView(text: $text)
            }
        }
    }

    private var selectedPrinter: SearchBrowseState.Printer? {
        printer ?? SearchBrowseState.live(sites: sites, projects: projects, printers: printers, store: store).printer
    }
}
