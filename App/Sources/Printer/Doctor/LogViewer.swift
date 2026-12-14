// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UniformTypeIdentifiers
import ForgeUI
import PrinterDoctor
import PrinterKit

/// The printer's own logs (Klipper's and Moonraker's), as read for the checks: filter by
/// level, search, and open at a finding's evidence with its lines marked. A `LogBrowser`
/// does the reading off the main actor and hands the list a page of lines at a time.
struct LogViewer: View {
    let doctor: PrinterDoctorStore
    var highlight: LogRange?
    @State private var file: String?
    @State private var minimum: LogLevel
    @State private var query = ""
    @State private var browser: LogBrowser?

    init(doctor: PrinterDoctorStore, highlight: LogRange? = nil, file: String? = nil) {
        self.doctor = doctor
        self.highlight = highlight
        _file = State(initialValue: highlight?.file ?? file)
        // Klipper writes a Stats line every second; hide them unless the evidence is one.
        _minimum = State(initialValue: .info)
    }

    private var document: LogDocument? {
        if let file, let match = doctor.logs.first(where: { $0.name == file }) { return match }
        return doctor.logs.first { $0.source == .klipper && !$0.name.contains(".log.") } ?? doctor.logs.first
    }

    var body: some View {
        Group {
            if let browser {
                LogLines(browser: browser, query: query)
            } else if document == nil {
                ContentUnavailableView("No logs", systemImage: "doc.text", description: Text("The printer's logs haven't been read."))
            } else {
                ProgressView()
            }
        }
        .navigationTitle(document?.name ?? String(localized: "Logs"))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: Text("Search the log"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Picker("Show", selection: $minimum) {
                        Text("Everything").tag(LogLevel.stats)
                        Text("Without stats").tag(LogLevel.info)
                        Text("Warnings and errors").tag(LogLevel.warning)
                        Text("Errors").tag(LogLevel.error)
                    }
                    if doctor.logs.count > 1 {
                        Picker("Log", selection: Binding(get: { document?.name }, set: { file = $0 })) {
                            ForEach(doctor.logs) { Text($0.name).tag(Optional($0.name)) }
                        }
                    }
                    if let browser {
                        Section {
                            ShareLink(item: LogFile(document: browser.document), preview: SharePreview(browser.document.name)) {
                                Label(browser.document.isTail ? "Share the lines read" : "Share the log", systemImage: "square.and.arrow.up")
                            }
                            if let url = browser.fileURL {
                                Link(destination: url) { Label("Open the whole log in the browser", systemImage: "safari") }
                            }
                        }
                    }
                } label: {
                    Label("Filter", systemImage: "line.3.horizontal.decrease.circle")
                }
            }
        }
        .task(id: document?.name) {
            guard let document else { browser = nil; return }
            let marked = highlight?.file == document.name && highlight?.source == document.source ? highlight?.lines : nil
            let made = LogBrowser(document: document, levels: doctor.levels[document.name] ?? [], highlight: marked,
                                  minimum: minimum, reader: doctor.reader)
            browser = made
            made.start()
        }
        .onChange(of: minimum) { browser?.show(minimum: minimum) }
        .task(id: query) {
            // Wait for a pause in typing; clearing the field shows everything at once.
            if !query.isEmpty { try? await Task.sleep(for: .milliseconds(300)) }
            guard !Task.isCancelled else { return }
            browser?.search(query)
        }
    }
}

private struct LogLines: View {
    let browser: LogBrowser
    let query: String

    var body: some View {
        ScrollViewReader { proxy in
            List {
                if browser.hasEarlier {
                    Button("Show earlier lines", systemImage: "chevron.up") { browser.showEarlier() }
                } else if browser.canLoadEarlier, browser.work == .idle {
                    Button("Read earlier lines from the printer", systemImage: "arrow.down.circle") { browser.loadEarlier() }
                }
                if let failure = browser.failure {
                    Label(failure, systemImage: "exclamationmark.triangle").foregroundStyle(Tokens.Color.Status.warning)
                }
                ForEach(browser.rows) { row in
                    LogRow(row: row)
                        .listRowBackground(row.marked ? Color(Tokens.Color.Status.warning).opacity(0.18) : nil)
                }
                if browser.hasLater {
                    Button("Show later lines", systemImage: "chevron.down") { browser.showLater() }
                }
            }
            .listStyle(.plain)
            .overlay {
                if browser.rows.isEmpty, browser.work == .idle {
                    if query.isEmpty {
                        ContentUnavailableView("Nothing at this level", systemImage: "line.3.horizontal.decrease.circle",
                                               description: Text("Choose Everything in the filter to see every line."))
                    } else {
                        ContentUnavailableView.search(text: query)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if browser.work != .idle { WorkBar(browser: browser) }
            }
            .onChange(of: browser.scrollTarget, initial: true) {
                if let target = browser.scrollTarget { proxy.scrollTo(target, anchor: .center) }
            }
        }
    }
}

private struct LogRow: View {
    let row: LogBrowser.Row

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s) {
            Text(row.id, format: .number.grouping(.never))
                .font(.caption2.monospacedDigit()).foregroundStyle(.tertiary)
                .frame(minWidth: 40, alignment: .trailing)
                .accessibilityLabel(Text("Line \(row.id)"))
            Text(row.text)
                .font(.caption.monospaced())
                .foregroundStyle(color)
                .lineLimit(row.level == .stats ? 3 : 8)
                .textSelection(.enabled)
        }
    }

    private var color: AnyShapeStyle {
        switch row.level {
        case .error: AnyShapeStyle(Tokens.Color.Status.critical)
        case .warning: AnyShapeStyle(Tokens.Color.Status.warning)
        case .info: AnyShapeStyle(.primary)
        case .stats: AnyShapeStyle(.secondary)
        }
    }
}

/// What the browser is doing, with a way to stop it.
private struct WorkBar: View {
    let browser: LogBrowser

    var body: some View {
        HStack(spacing: Tokens.Spacing.s) {
            switch browser.work {
            case .reading(let share):
                ProgressView(value: share) { Text(browser.filter.query.isEmpty ? "Filtering the log…" : "Searching the log…") }
            default:
                ProgressView { Text("Reading earlier lines from the printer…") }
            }
            Button("Stop", role: .cancel) { browser.cancel() }
                .actionButton(.secondary)
        }
        .font(.callout)
        .padding(Tokens.Spacing.m)
        .background(.bar)
    }
}

/// The lines read, as a `.log` file for the share sheet. Written only when shared.
struct LogFile: Transferable {
    let document: LogDocument

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .log) { file in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(file.document.name)
            try await write(file.document, to: url)
            return SentTransferredFile(url)
        }
    }

    @concurrent
    private static func write(_ document: LogDocument, to url: URL) async throws {
        var data = Data()
        data.reserveCapacity(document.lines.reduce(0) { $0 + $1.utf8.count + 1 })
        for line in document.lines {
            data.append(contentsOf: line.utf8)
            data.append(0x0A)
        }
        try data.write(to: url, options: .atomic)
    }
}
