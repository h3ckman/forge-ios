// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import ForgeUI
import PrinterKit
import SwiftUI

// Search's printer lists at every layout class (D-25) and an accessibility size, and in their
// states: loaded, loading, empty, not connected and couldn't load. The data is made up.

private enum PrinterListsPreviewData {
    static let now = Date.now

    static let files = [
        RemoteFile(path: "bracket_PLA.gcode", modified: now.addingTimeInterval(-3_600), size: 2_480_000),
        RemoteFile(path: "parts/hinge_left_PETG.gcode", modified: now.addingTimeInterval(-90_000), size: 812_000),
        RemoteFile(path: "benchy_0.4n_PLA.gcode", modified: now.addingTimeInterval(-400_000), size: 3_100_000),
    ]

    static let macros = [
        Macro(name: "PRINT_START", description: "Heats, homes and levels before a print"),
        Macro(name: "PRINT_END", description: "Parks the head and cools down"),
        Macro(name: "LOAD_FILAMENT"),
    ]

    static let history = [
        JobRecord(id: "7", file: "bracket_PLA.gcode", state: .complete, started: now.addingTimeInterval(-9_000),
                  ended: now.addingTimeInterval(-3_600), printingTime: 5_300),
        JobRecord(id: "6", file: "hinge_left_PETG.gcode", state: .cancelled, started: now.addingTimeInterval(-92_000),
                  ended: now.addingTimeInterval(-90_000), printingTime: 1_900),
        JobRecord(id: "5", file: "benchy_0.4n_PLA.gcode", state: .error, started: now.addingTimeInterval(-410_000),
                  ended: now.addingTimeInterval(-400_000), printingTime: 9_800),
    ]
}

private struct PrinterListsPreview: View {
    enum Kind { case files, macros, history }
    enum Phase { case loaded, loading, empty, notConnected, failed }
    let list: Kind
    let state: Phase
    let layout: WorkspaceLayout

    var body: some View {
        NavigationStack {
            switch list {
            case .files: PrinterFilesListView(printer: printer)
            case .macros: PrinterMacrosListView(printer: printer)
            case .history: PrinterHistoryListView(printer: printer)
            }
        }
        .environment(\.workspaceLayout, layout)
        .environment(\.horizontalSizeClass, layout == .compact ? .compact : .regular)
    }

    private var printer: SearchBrowseState.Printer {
        var printer = SearchBrowseState.Printer(name: "Workshop")
        guard state != .notConnected else { return printer }
        printer.files = loader(PrinterListsPreviewData.files)
        printer.macros = loader(PrinterListsPreviewData.macros)
        printer.history = loader(PrinterListsPreviewData.history)
        return printer
    }

    private func loader<Item: Sendable>(_ items: [Item]) -> @MainActor () async throws -> [Item] {
        let state = state
        return {
            switch state {
            case .loaded, .notConnected: return items
            case .loading:
                try await Task.sleep(for: .seconds(3_600))
                return items
            case .empty: return []
            case .failed: throw URLError(.timedOut)
            }
        }
    }
}

#Preview("Files · compact") { PrinterListsPreview(list: .files, state: .loaded, layout: .compact) }
#Preview("Files · medium") { PrinterListsPreview(list: .files, state: .loaded, layout: .medium) }
#Preview("Files · expanded") { PrinterListsPreview(list: .files, state: .loaded, layout: .expanded) }
#Preview("Files · large") { PrinterListsPreview(list: .files, state: .loaded, layout: .large) }
#Preview("Files · compact height") {
    PrinterListsPreview(list: .files, state: .loaded, layout: .compact).environment(\.verticalSizeClass, .compact)
}
#Preview("Files · compact · AX5") {
    PrinterListsPreview(list: .files, state: .loaded, layout: .compact).dynamicTypeSize(.accessibility5)
}
#Preview("Files · loading") { PrinterListsPreview(list: .files, state: .loading, layout: .compact) }
#Preview("Files · empty") { PrinterListsPreview(list: .files, state: .empty, layout: .compact) }
#Preview("Files · not connected") { PrinterListsPreview(list: .files, state: .notConnected, layout: .compact) }
#Preview("Files · couldn't load") { PrinterListsPreview(list: .files, state: .failed, layout: .compact) }
#Preview("Macros · compact") { PrinterListsPreview(list: .macros, state: .loaded, layout: .compact) }
#Preview("Macros · expanded") { PrinterListsPreview(list: .macros, state: .loaded, layout: .expanded) }
#Preview("History · compact") { PrinterListsPreview(list: .history, state: .loaded, layout: .compact) }
#Preview("History · expanded") { PrinterListsPreview(list: .history, state: .loaded, layout: .expanded) }
#Preview("History · compact · AX5") {
    PrinterListsPreview(list: .history, state: .loaded, layout: .compact).dynamicTypeSize(.accessibility5)
}
#Preview("History · loading") { PrinterListsPreview(list: .history, state: .loading, layout: .compact) }
#endif
