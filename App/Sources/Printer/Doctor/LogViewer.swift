// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import PrinterDoctor

/// The printer's own logs (Klipper's and Moonraker's), as read for the checks: filter by
/// level, search, and open at a finding's evidence with its lines marked.
struct LogViewer: View {
    let doctor: PrinterDoctorStore
    var highlight: LogRange?
    @State private var file: String?
    @State private var minimum: LogLevel
    @State private var query = ""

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
            if let document {
                LogLines(document: document, levels: doctor.levels[document.name] ?? [], minimum: minimum, query: query,
                         highlight: highlight?.file == document.name ? highlight?.lines : nil)
            } else {
                ContentUnavailableView("No logs", systemImage: "doc.text", description: Text("The printer's logs haven't been read."))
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
                } label: {
                    Label("Filter", systemImage: "line.3.horizontal.decrease.circle")
                }
            }
        }
    }
}

private struct LogLines: View {
    let document: LogDocument
    let levels: [LogLevel]
    let minimum: LogLevel
    let query: String
    let highlight: ClosedRange<Int>?

    struct Row: Identifiable {
        let id: Int   // line number
        let text: String
        let level: LogLevel
    }

    private var rows: [Row] {
        var rows: [Row] = []
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        for (index, text) in document.lines.enumerated() {
            let number = index + 1
            let level = levels.indices.contains(index) ? levels[index] : .info
            let marked = highlight?.contains(number) ?? false
            guard marked || level >= minimum else { continue }
            guard trimmed.isEmpty || text.localizedCaseInsensitiveContains(trimmed) else { continue }
            rows.append(Row(id: number, text: text, level: level))
        }
        return rows
    }

    var body: some View {
        let rows = rows
        ScrollViewReader { proxy in
            List(rows) { row in
                HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s) {
                    Text(row.id, format: .number.grouping(.never))
                        .font(.caption2.monospacedDigit()).foregroundStyle(.tertiary)
                        .frame(minWidth: 40, alignment: .trailing)
                        .accessibilityLabel(Text("Line \(row.id)"))
                    Text(row.text)
                        .font(.caption.monospaced())
                        .foregroundStyle(color(row.level))
                        .lineLimit(row.level == .stats ? 3 : 8)
                        .textSelection(.enabled)
                }
                .listRowBackground(highlight?.contains(row.id) == true ? Color(Tokens.Color.Status.warning).opacity(0.18) : nil)
            }
            .listStyle(.plain)
            .overlay {
                if rows.isEmpty { ContentUnavailableView.search(text: query) }
            }
            .task(id: highlight) {
                if let first = highlight?.lowerBound { proxy.scrollTo(first, anchor: .center) }
            }
        }
    }

    private func color(_ level: LogLevel) -> AnyShapeStyle {
        switch level {
        case .error: AnyShapeStyle(Tokens.Color.Status.critical)
        case .warning: AnyShapeStyle(Tokens.Color.Status.warning)
        case .info: AnyShapeStyle(.primary)
        case .stats: AnyShapeStyle(.secondary)
        }
    }
}
