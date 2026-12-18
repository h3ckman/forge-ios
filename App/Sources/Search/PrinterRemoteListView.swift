// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// What Search's printer lists share: loading a list from the printer and its states (UI-22).
/// Not connected and couldn't load (with Retry) are `ContentUnavailableView`s; loading shows
/// the list laid out with placeholder rows, redacted (UI-47); pulling down loads it again. The
/// lists only read: starting a file goes through the preflight (D-17) and running a macro moves
/// the printer, so both stay on the Printer tab.
struct PrinterRemoteListView<Item, Content: View>: View {
    let printerName: String
    /// Loads the list; nil while the printer isn't connected.
    let load: (@MainActor () async throws -> [Item])?
    /// What an empty list says.
    let empty: ContentMessage
    /// Rows to lay out, redacted, while the list loads.
    let placeholder: [Item]
    /// The list for the items.
    @ViewBuilder let content: ([Item]) -> Content
    @State private var items: [Item]?
    @State private var failure: String?
    @State private var attempt = 0

    var body: some View {
        ContentStateView(phase) {
            content(items ?? [])
        } placeholder: {
            content(placeholder)
        }
        .task(id: attempt) { await reload() }
        .refreshable { await reload() }
    }

    private var phase: ContentPhase {
        guard load != nil else {
            return .offline(ContentMessage(Text("Not Connected"), systemImage: "wifi.slash",
                                           description: Text("Thingforge shows this when \(printerName) is connected.")))
        }
        if let failure {
            return .failed(ContentMessage(Text("Couldn't Load"), systemImage: "exclamationmark.triangle",
                                          description: Text(failure), action: .retry(retry)),
                           details: nil)
        }
        guard let items else { return .loading(.redacted) }
        return items.isEmpty ? .empty(empty) : .content
    }

    private func retry() {
        failure = nil
        items = nil
        attempt += 1
    }

    private func reload() async {
        guard let load else { return }
        do {
            items = try await load()
            failure = nil
        } catch {
            failure = PrinterErrorText.connecting(error)
        }
    }
}
