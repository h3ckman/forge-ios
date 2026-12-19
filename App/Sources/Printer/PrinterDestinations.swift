// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// What each `PrinterRoute` shows, at the Printer tab's stack root.
struct PrinterDestinations: ViewModifier {
    let store: PrinterStore
    let library: PrinterLibrary
    @AppStorage(OverhaulSwitch.rebuilt.rawValue) private var rebuilt = false

    func body(content: Content) -> some View {
        content.navigationDestination(for: PrinterRoute.self) { route in
            switch route {
            case .health:
                if rebuilt { PrinterHealthPageView() } else { PrinterHealthView(store: store) }
            case .log(let highlight):
                if rebuilt { LogTextView(highlight: highlight) } else { LogViewer(doctor: store.doctor, highlight: highlight) }
            case .logFile(let name):
                if rebuilt { LogTextView(file: name) } else { LogViewer(doctor: store.doctor, file: name) }
            case .printers:
                if rebuilt { PrintersView(library: library) } else { PrinterListView(library: library) }
            case .help(let topic):
                if let page = HelpPage(topic) {
                    HelpView(page)
                } else {
                    ContentUnavailableView("No Help Page", systemImage: "questionmark.circle")
                }
            }
        }
    }
}

extension View {
    /// Pushes the Printer tab's pages; put it on the view at the stack's root.
    func printerDestinations(store: PrinterStore, library: PrinterLibrary) -> some View {
        modifier(PrinterDestinations(store: store, library: library))
    }
}
