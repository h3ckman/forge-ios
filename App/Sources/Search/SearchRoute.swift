// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The pages Search pushes besides the catalog's (`CatalogRoute`): the printer's lists, a help
/// page and every recent search. A route carries values only; the printer's loaders are read
/// at the destination (`SearchDestinations`).
enum SearchRoute: Hashable {
    /// The printer's files, those matching the text when it's given (results' See All).
    case printerFiles(matching: String?)
    case printerMacros
    case printerHistory
    case help(HelpTopic)
    /// Every search kept on this device, from the landing's See All.
    case recentSearches
}
