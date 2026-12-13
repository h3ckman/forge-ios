// SPDX-License-Identifier: AGPL-3.0-only
import PrinterKit
import SwiftUI

/// The printer's files, macros and past jobs, opened from Search's *Printer* rows. They only
/// read: starting a file goes through the preflight (D-17) and running a macro moves the
/// printer, so both stay on the Printer tab.
struct PrinterListPage<Item: Identifiable, Row: View>: View {
    let title: LocalizedStringKey
    let printer: String
    let emptyTitle: LocalizedStringKey
    let emptySymbol: String
    let load: (@MainActor () async throws -> [Item])?
    var filter: ((Item) -> Bool)? = nil
    @ViewBuilder var row: (Item) -> Row
    @State private var items: [Item]?
    @State private var failure: String?

    var body: some View {
        List {
            if let items {
                Section {
                    ForEach(items.filter { filter?($0) ?? true }) { row($0) }
                } footer: {
                    Text("On \(printer)")
                }
            }
        }
        .overlay {
            if load == nil {
                ContentUnavailableView("Not connected", systemImage: "wifi.slash",
                                       description: Text("Thingforge shows this when \(printer) is connected."))
            } else if let failure {
                ContentUnavailableView("Couldn't load", systemImage: "exclamationmark.triangle", description: Text(failure))
            } else if items == nil {
                ProgressView()
            } else if items?.isEmpty == true {
                ContentUnavailableView(emptyTitle, systemImage: emptySymbol)
            }
        }
        .navigationTitle(title)
        .task {
            guard let load else { return }
            do { items = try await load() } catch { failure = PrinterErrorText.connecting(error) }
        }
        .refreshable {
            guard let load else { return }
            do { items = try await load(); failure = nil } catch { failure = PrinterErrorText.connecting(error) }
        }
    }
}

extension RemoteFile: @retroactive Identifiable {
    public var id: String { (location ?? "") + "/" + path }
    /// The file's name without its folder.
    var name: String { (path as NSString).lastPathComponent }
}

/// One file on the printer: its name, when it changed and its size.
struct PrinterFileRow: View {
    let file: RemoteFile

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(file.name)
                Text(Self.detail(file)).font(.caption).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: "doc.text")
        }
    }

    static func detail(_ file: RemoteFile) -> String {
        [file.modified.map { $0.formatted(.relative(presentation: .named)) },
         file.size.map { Int64($0).formatted(.byteCount(style: .file)) }]
            .compactMap { $0 }.joined(separator: " · ")
    }
}

extension PrinterListPage where Item == RemoteFile, Row == PrinterFileRow {
    static func files(_ printer: SearchBrowseState.Printer, matching query: String = "") -> Self {
        PrinterListPage(title: "Files", printer: printer.name, emptyTitle: "No files", emptySymbol: "doc",
                        load: printer.files,
                        filter: query.isEmpty ? nil : { $0.path.localizedCaseInsensitiveContains(query) },
                        row: { PrinterFileRow(file: $0) })
    }
}

extension PrinterListPage where Item == Macro, Row == AnyView {
    static func macros(_ printer: SearchBrowseState.Printer) -> Self {
        PrinterListPage(title: "Macros", printer: printer.name, emptyTitle: "No macros", emptySymbol: "number",
                        load: printer.macros,
                        row: { macro in
                            AnyView(VStack(alignment: .leading, spacing: 2) {
                                Text(macro.name).monospaced()
                                if let description = macro.description { Text(description).font(.caption).foregroundStyle(.secondary) }
                            })
                        })
    }
}

extension PrinterListPage where Item == JobRecord, Row == AnyView {
    static func history(_ printer: SearchBrowseState.Printer) -> Self {
        PrinterListPage(title: "History", printer: printer.name, emptyTitle: "No prints yet", emptySymbol: "clock",
                        load: printer.history,
                        row: { job in
                            AnyView(VStack(alignment: .leading, spacing: 2) {
                                Text((job.file as NSString).lastPathComponent)
                                Text(PrinterHistoryText.detail(job)).font(.caption).foregroundStyle(.secondary)
                            })
                        })
    }
}

/// A past job in words: how it ended, when, and how long it printed.
enum PrinterHistoryText {
    static func detail(_ job: JobRecord) -> String {
        let ended: String = switch job.state {
        case .complete: String(localized: "Finished")
        case .cancelled: String(localized: "Cancelled")
        case .error: String(localized: "Failed")
        case .printing: String(localized: "Printing")
        case .paused: String(localized: "Paused")
        case .idle, .other: String(localized: "Ended")
        }
        let when = (job.ended ?? job.started).map { $0.formatted(date: .abbreviated, time: .shortened) }
        let time = job.printingTime.map { Duration.seconds($0).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)) }
        return [ended, when, time].compactMap { $0 }.joined(separator: " · ")
    }
}
