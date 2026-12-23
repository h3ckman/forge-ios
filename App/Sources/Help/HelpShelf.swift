// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The help library's sections, in order, each with its topics. A page whose topic no section
/// names goes under More, so a new page always shows.
enum HelpShelf: CaseIterable, Identifiable {
    case start, making, printing, more

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .start: "Getting Started"
        case .making: "Making"
        case .printing: "Printing"
        case .more: "More"
        }
    }

    private var topics: [HelpTopic] {
        switch self {
        case .start: [.gettingStarted, .words, .privacy, .appearance]
        case .making: [.projectsFolder, .plate, .slicing, .measuring, .generators, .ai]
        case .printing: [.printers, .printerDoctor, .zeroconf]
        case .more: []
        }
    }

    /// The pages in each section, in the section's order; empty sections left out.
    static func sections(_ pages: [HelpPage]) -> [(shelf: HelpShelf, pages: [HelpPage])] {
        let named = Set(allCases.flatMap(\.topics))
        return allCases.compactMap { shelf in
            let shown = shelf == .more
                ? pages.filter { !named.contains($0.topic) }
                : shelf.topics.compactMap { topic in pages.first { $0.topic == topic } }
            return shown.isEmpty ? nil : (shelf, shown)
        }
    }
}
