// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterDoctor
import PrinterKit
import SwiftUI

/// A printer's log (Klipper's or Moonraker's), as read for the checks: the lines in a plain list,
/// searchable, filtered by level from the Filter menu, and opened at a finding's evidence with
/// those lines marked. A `LogBrowser` reads off the main actor and hands the list a page at a
/// time; paging rows show more, or read further back from the printer. While it works, a bar at
/// the bottom shows its progress and Stop, as Quick Look's find bar sits at the bottom of a file.
struct LogTextView: View {
    var highlight: LogRange?
    @Environment(PrinterStore.self) private var store
    @State private var file: String?
    /// Klipper writes a Stats line every second; they're hidden unless the evidence is one.
    @State private var minimum = LogLevel.info
    @State private var query = ""
    @State private var browser: LogBrowser?

    init(highlight: LogRange? = nil, file: String? = nil) {
        self.highlight = highlight
        _file = State(initialValue: highlight?.file ?? file)
    }

    private var doctor: PrinterDoctorStore { store.doctor }

    /// The chosen log, or Klipper's current one, or the first.
    private var document: LogDocument? {
        if let file, let match = doctor.logs.first(where: { $0.name == file }) { return match }
        return doctor.logs.first { $0.source == .klipper && !$0.name.contains(".log.") } ?? doctor.logs.first
    }

    var body: some View {
        content
            .navigationTitle(document?.name ?? String(localized: "Logs"))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: Text("Search the Log"))
            .toolbar {
                ToolbarItem(placement: .primaryAction) { filterMenu }
            }
            .stickyBar(.bottom, spacing: nil) {
                if let browser, browser.work != .idle { LogWorkBarView(browser: browser) }
            }
            .onChange(of: doctor.logs.map(\.name), initial: true) {
                if file == nil { file = document?.name }
            }
            .task(id: document?.name) { open(document) }
            .onChange(of: minimum) { browser?.show(minimum: minimum) }
            .task(id: query) {
                // Wait for a pause in typing; clearing the field shows everything at once.
                if !query.isEmpty { try? await Task.sleep(for: .milliseconds(300)) }
                guard !Task.isCancelled else { return }
                browser?.search(query)
            }
    }

    @ViewBuilder private var content: some View {
        if let browser {
            lines(browser)
        } else if document == nil {
            ContentUnavailableView("No Logs", systemImage: "doc.text", description: Text("The printer's logs haven't been read."))
        } else {
            ProgressView()
        }
    }

    // MARK: Lines

    private func lines(_ browser: LogBrowser) -> some View {
        ScrollViewReader { proxy in
            List {
                if browser.hasEarlier {
                    Button("Show Earlier Lines", systemImage: "chevron.up") { browser.showEarlier() }
                        .accessibilityIdentifier("log.show-earlier")
                } else if browser.canLoadEarlier, browser.work == .idle {
                    Button("Read Earlier Lines from the Printer", systemImage: "arrow.down.circle") { browser.loadEarlier() }
                        .accessibilityIdentifier("log.read-earlier")
                }
                if let failure = browser.failure {
                    Label {
                        Text(failure)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Tokens.Color.Status.warning)
                    }
                }
                ForEach(browser.rows) { LogLineRowView(row: $0) }
                if browser.hasLater {
                    Button("Show Later Lines", systemImage: "chevron.down") { browser.showLater() }
                        .accessibilityIdentifier("log.show-later")
                }
            }
            .listStyle(.plain)
            .overlay {
                if browser.rows.isEmpty, browser.work == .idle {
                    if query.isEmpty {
                        ContentUnavailableView("Nothing at This Level", systemImage: "line.3.horizontal.decrease.circle",
                                               description: Text("Choose Everything in the filter to see every line."))
                    } else {
                        ContentUnavailableView.search(text: query)
                    }
                }
            }
            .onChange(of: browser.scrollTarget, initial: true) {
                if let target = browser.scrollTarget { proxy.scrollTo(target, anchor: .center) }
            }
        }
    }

    private func open(_ document: LogDocument?) {
        guard let document else { browser = nil; return }
        let marked = highlight?.file == document.name && highlight?.source == document.source ? highlight?.lines : nil
        let made = LogBrowser(document: document, levels: doctor.levels[document.name] ?? [], highlight: marked,
                              minimum: minimum, reader: doctor.reader)
        browser = made
        made.start()
    }

    // MARK: Filter

    private var filterMenu: some View {
        Menu {
            Picker("Show", selection: $minimum) {
                Text("Everything").tag(LogLevel.stats)
                Text("Without Stats").tag(LogLevel.info)
                Text("Warnings and Errors").tag(LogLevel.warning)
                Text("Errors").tag(LogLevel.error)
            }
            if doctor.logs.count > 1 {
                Picker("Log", selection: $file) {
                    ForEach(doctor.logs) { Text($0.name).tag(Optional($0.name)) }
                }
            }
            if let browser {
                Section {
                    ShareLink(item: LogFile(document: browser.document), preview: SharePreview(browser.document.name)) {
                        Label(browser.document.isTail ? LocalizedStringKey("Share the Lines Read") : "Share the Log",
                              systemImage: "square.and.arrow.up")
                    }
                    if let url = browser.fileURL {
                        Link(destination: url) {
                            Label("Open the Whole Log in the Browser", systemImage: "arrow.up.forward")
                        }
                    }
                }
            }
        } label: {
            Label("Filter", systemImage: "line.3.horizontal.decrease.circle")
        }
        .accessibilityIdentifier("log.filter")
    }
}
