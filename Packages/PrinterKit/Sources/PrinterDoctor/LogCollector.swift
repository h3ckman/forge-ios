// SPDX-License-Identifier: MPL-2.0
import Foundation
import PrinterKit

/// Fetches what the checks read, through the connection's read-only capabilities:
/// `JobHistory` and `LogReading`. Long logs are read from the end, within a byte budget
/// per source; when the current file is shorter than the budget, the newest rotated file
/// fills the rest.
public struct LogCollector: Sendable {
    /// Bytes of each source to read at most.
    public var budget: [LogSource: Int] = [.klipper: 8_000_000, .moonraker: 1_000_000]
    /// History jobs to read.
    public var historyLimit = 20

    public init() {}

    public struct Collected: Sendable {
        public var history: [JobRecord]
        public var logs: [LogDocument]
    }

    public func collect(from connection: any PrinterConnection) async throws -> Collected {
        var history: [JobRecord] = []
        if let jobs = connection as? any JobHistory, await connection.capabilities.contains(.jobHistory) {
            history = try await jobs.history(limit: historyLimit)
        }
        var logs: [LogDocument] = []
        if let reader = connection as? any LogReading, await connection.capabilities.contains(.logReading) {
            logs = try await collectLogs(from: reader)
        }
        return Collected(history: history, logs: logs)
    }

    func collectLogs(from reader: any LogReading) async throws -> [LogDocument] {
        let files = try await reader.logFiles()
        var documents: [LogDocument] = []
        for source in LogSource.allCases {
            var remaining = budget[source] ?? 0
            for file in Self.newestFirst(files.filter { LogSource(fileName: $0.path) == source }).prefix(2) where remaining > 0 {
                let text = try await reader.readLog(file.path, lastBytes: remaining)
                documents.append(LogDocument(source: source, name: file.name, text: text.text, isTail: text.isTail, offset: text.offset))
                remaining -= text.text.utf8.count
                if text.isTail { break }
            }
        }
        return documents
    }

    /// The current file first (no date suffix), then rotated files newest first.
    static func newestFirst(_ files: [RemoteFile]) -> [RemoteFile] {
        files.sorted { a, b in
            let aCurrent = !a.name.contains(".log."), bCurrent = !b.name.contains(".log.")
            if aCurrent != bCurrent { return aCurrent }
            if let x = a.modified, let y = b.modified, x != y { return x > y }
            return a.name > b.name
        }
    }
}
