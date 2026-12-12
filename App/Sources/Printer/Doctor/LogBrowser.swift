// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import PrinterDoctor
import PrinterKit

/// One log as the log viewer shows it. A printer's `klippy.log` runs to tens of megabytes,
/// so nothing here touches every line on the main actor: filtering and search run off it
/// (with progress, and cancelled by the next change), and the list gets a window of a few
/// hundred lines around the evidence that grows a page at a time. Lines from before what
/// the doctor read come from the printer by byte range, on request.
@MainActor @Observable
final class LogBrowser {
    struct Row: Identifiable, Equatable {
        /// The line number.
        let id: Int
        let text: String
        let level: LogLevel
        let marked: Bool
    }

    enum Work: Equatable {
        case idle
        /// Filtering or searching, with the share read so far.
        case reading(Double)
        case loadingEarlier
    }

    /// Lines added to the window at a time.
    nonisolated static let page = 300
    /// Bytes asked of the printer at a time when reading further back.
    nonisolated static let earlierChunk = 1_000_000

    private(set) var document: LogDocument
    private(set) var rows: [Row] = []
    /// Lines that pass the filter, in all that's loaded.
    private(set) var matchCount = 0
    private(set) var work: Work = .idle
    private(set) var failure: String?
    /// The line the list should bring into view after a change.
    private(set) var scrollTarget: Int?
    private(set) var filter: LogFilter

    private var levels: [LogLevel]
    private var highlight: ClosedRange<Int>?
    private var matches: [Int] = []
    private var window: Range<Int> = 0..<0
    private let reader: (any LogReading)?
    private var task: Task<Void, Never>?

    init(document: LogDocument, levels: [LogLevel], highlight: ClosedRange<Int>?, minimum: LogLevel, reader: (any LogReading)?) {
        self.document = document
        self.levels = levels
        self.highlight = highlight
        self.reader = reader
        filter = LogFilter(minimum: minimum, keep: highlight)
    }

    var hasEarlier: Bool { window.lowerBound > 0 }
    var hasLater: Bool { window.upperBound < matches.count }
    /// The loaded lines start partway into the file, and the printer can send what's before.
    var canLoadEarlier: Bool { reader != nil && (document.startOffset ?? 0) > 0 }
    /// Where a browser can open the whole file.
    var fileURL: URL? { reader?.logURL(document.name) }

    // MARK: Changes

    /// Shows the lines at `minimum` and above (and the evidence, whatever its level).
    func show(minimum: LogLevel) {
        guard minimum != filter.minimum else { return }
        filter.minimum = minimum
        refilter(around: visibleAnchor)
    }

    /// Searches every loaded line, off the main actor.
    func search(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard trimmed != filter.query else { return }
        filter.query = trimmed
        refilter(around: trimmed.isEmpty ? visibleAnchor : highlight?.lowerBound)
    }

    /// Opens at the evidence, or at the end of the log when there's none.
    func start() {
        guard task == nil, rows.isEmpty else { return }
        refilter(around: highlight?.lowerBound)
    }

    func showEarlier() {
        let first = rows.first?.id
        window = max(0, window.lowerBound - Self.page)..<window.upperBound
        buildRows()
        scrollTarget = first
    }

    func showLater() {
        window = window.lowerBound..<min(matches.count, window.upperBound + Self.page)
        buildRows()
    }

    /// Reads the megabyte before the loaded lines from the printer and puts it in front.
    func loadEarlier() {
        guard let reader, let start = document.startOffset, start > 0 else { return }
        task?.cancel()
        work = .loadingEarlier
        failure = nil
        let document = document, first = rows.first?.id
        task = Task {
            do {
                let grown = try await Self.earlier(document, from: reader, before: start)
                try Task.checkCancellation()
                self.document = grown.document
                levels = grown.levels + levels
                highlight = highlight.map { ($0.lowerBound + grown.added)...($0.upperBound + grown.added) }
                filter.keep = highlight
                task = nil
                refilter(around: first.map { $0 + grown.added }, scrollBack: true)
            } catch {
                // Cancelled: whoever cancelled it set the state.
                guard !Task.isCancelled, !(error is CancellationError) else { return }
                failure = PrinterErrorText.connecting(error)
                work = .idle
                task = nil
            }
        }
    }

    /// Stops the search or the read in progress.
    func cancel() {
        task?.cancel()
        task = nil
        work = .idle
    }

    // MARK: Window

    /// The line at the top of what's shown, to keep in view across a change.
    private var visibleAnchor: Int? { rows.first(where: { $0.marked })?.id ?? rows.dropFirst(rows.count / 2).first?.id }

    private func refilter(around anchor: Int?, scrollBack: Bool = false) {
        task?.cancel()
        work = .reading(0)
        let document = document, levels = levels, filter = filter
        let progress: @Sendable (Double) -> Void = { [weak self] share in
            Task { @MainActor in if case .reading = self?.work { self?.work = .reading(share) } }
        }
        task = Task {
            do {
                let matches = try await Self.match(document, levels: levels, filter: filter, progress: progress)
                try Task.checkCancellation()
                self.matches = matches
                matchCount = matches.count
                place(around: anchor, earlierFirst: scrollBack)
                work = .idle
                task = nil
            } catch {
                // Cancelled by a newer change, which set its own state.
            }
        }
    }

    /// A window of `page` lines around `anchor` (the nearest passing line at or after it),
    /// or the last page when there's no anchor.
    private func place(around anchor: Int?, earlierFirst: Bool) {
        let count = matches.count
        let center: Int
        if let anchor {
            center = min(count - 1, Self.firstIndex(in: matches, atLeast: anchor))
        } else {
            center = count - 1
        }
        if earlierFirst {
            // Lines just read from the printer: show a page of them above the anchor.
            window = max(0, center - Self.page)..<min(count, center + Self.page)
        } else {
            let lower = max(0, center - Self.page / 2)
            window = lower..<min(count, max(center + 1, lower + Self.page))
        }
        buildRows()
        scrollTarget = matches.indices.contains(center) ? matches[center] : nil
    }

    private func buildRows() {
        guard !window.isEmpty else { rows = []; return }
        rows = matches[window].map { number in
            let index = number - 1
            return Row(id: number, text: document.lines[index], level: index < levels.count ? levels[index] : .info,
                       marked: highlight?.contains(number) ?? false)
        }
    }

    // MARK: Off the main actor

    @concurrent
    private nonisolated static func match(_ document: LogDocument, levels: [LogLevel], filter: LogFilter,
                                          progress: @escaping @Sendable (Double) -> Void) async throws -> [Int] {
        try filter.lines(of: document, levels: levels, progress: progress)
    }

    @concurrent
    private nonisolated static func earlier(_ document: LogDocument, from reader: any LogReading, before start: Int) async throws
        -> (document: LogDocument, levels: [LogLevel], added: Int) {
        var document = document
        var chunk = earlierChunk
        // A line longer than the chunk brings nothing whole in: ask for more, up to 8 MB.
        while true {
            let text = try await reader.readLog(document.name, bytes: max(0, start - chunk)..<start)
            try Task.checkCancellation()
            let added = document.prepend(text)
            if added > 0 || start - chunk <= 0 || chunk >= 8 * earlierChunk {
                let levels = document.lines.prefix(added).map { LogLevel.of($0, source: document.source) }
                return (document, levels, added)
            }
            chunk *= 2
        }
    }

    /// The first index whose value is at least `value`, in sorted `values` (`values.count`
    /// when none is).
    nonisolated static func firstIndex(in values: [Int], atLeast value: Int) -> Int {
        var low = 0, high = values.count
        while low < high {
            let mid = (low + high) / 2
            if values[mid] < value { low = mid + 1 } else { high = mid }
        }
        return low
    }
}
