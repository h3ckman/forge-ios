// SPDX-License-Identifier: MPL-2.0
import Foundation

/// How much the store keeps: reports and metrics younger than `maxAge`, at most `maxBytes`
/// together, oldest removed first.
public struct RetentionLimits: Sendable, Hashable {
    public var maxAge: TimeInterval
    public var maxBytes: Int

    public init(maxAge: TimeInterval, maxBytes: Int) {
        self.maxAge = maxAge
        self.maxBytes = maxBytes
    }

    /// 30 days or 10 MB.
    public static let standard = RetentionLimits(maxAge: 30 * 86_400, maxBytes: 10_000_000)
}

/// The reports, the daily metrics and the context timeline, as files in one folder
/// (Application Support/Diagnostics in the app). Nothing here sends anything anywhere.
///
/// Files are named `<received, ms since 1970>_<id>.json`, so retention can sort and drop them
/// without reading them.
public actor ReportStore {
    public nonisolated let directory: URL
    public let limits: RetentionLimits
    private var timeline: ContextTimeline?
    private let fm = FileManager.default

    public init(directory: URL, limits: RetentionLimits = .standard) {
        self.directory = directory
        self.limits = limits
    }

    /// Application Support/Diagnostics, excluded from backups (reports describe this device
    /// and its build, and are of no use restored onto another).
    public static func defaultDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Diagnostics", isDirectory: true)
    }

    private var reportsFolder: URL { directory.appendingPathComponent("reports", isDirectory: true) }
    private var metricsFolder: URL { directory.appendingPathComponent("metrics", isDirectory: true) }
    private var contextFile: URL { directory.appendingPathComponent("context.json") }

    private func prepare(_ folder: URL) throws {
        guard !fm.fileExists(atPath: folder.path) else { return }
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        #if os(iOS) || os(macOS) || os(visionOS)
        var root = directory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? root.setResourceValues(values)
        #endif
    }

    // MARK: Context

    /// Records what the app is doing now. Called on every change the context tracks; writes a
    /// small file, so a report delivered after a crash finds the context from before it.
    public func record(_ context: DiagnosticsContext) {
        var t = loadTimeline()
        t.record(context)
        timeline = t
        try? prepare(directory)
        if let data = try? Self.encoder.encode(t) { try? data.write(to: contextFile, options: .atomic) }
    }

    public func contextTimeline() -> ContextTimeline { loadTimeline() }

    private func loadTimeline() -> ContextTimeline {
        if let timeline { return timeline }
        let t = (try? Data(contentsOf: contextFile)).flatMap { try? Self.decoder.decode(ContextTimeline.self, from: $0) } ?? ContextTimeline()
        timeline = t
        return t
    }

    // MARK: Reports

    /// Keeps the diagnostics of one payload, each with the context of its time. Returns the
    /// reports that weren't already kept.
    @discardableResult
    public func add(_ payload: DiagnosticPayload, receivedAt: Date = .now) throws -> [ProblemReport] {
        try prepare(reportsFolder)
        let known = Set(files(in: reportsFolder).map(\.id))
        let timeline = loadTimeline()
        var added: [ProblemReport] = []
        for d in payload.diagnostics {
            let when = payload.timeStampEnd ?? payload.timeStampBegin
            let context = timeline.context(at: when, build: d.metadata.appBuild)
            let report = ProblemReport(diagnostic: d, payloadBegin: payload.timeStampBegin, payloadEnd: payload.timeStampEnd,
                                       context: context, receivedAt: receivedAt)
            guard !known.contains(report.id), !added.contains(where: { $0.id == report.id }) else { continue }
            try write(report)
            added.append(report)
        }
        prune(now: receivedAt)
        return added
    }

    /// Every report, newest first. A file that can't be read is skipped.
    public func reports() -> [ProblemReport] {
        // Newest first; reports from the same moment by id, so the order never changes between launches.
        files(in: reportsFolder).sorted { $0.received != $1.received ? $0.received > $1.received : $0.id < $1.id }.compactMap {
            (try? Data(contentsOf: $0.url)).flatMap { try? ProblemReport.decode($0) }
        }
    }

    public func report(id: String) -> ProblemReport? {
        guard let file = files(in: reportsFolder).first(where: { $0.id == id }) else { return nil }
        return (try? Data(contentsOf: file.url)).flatMap { try? ProblemReport.decode($0) }
    }

    /// Rewrites a kept report in its own file (its name keeps the original receipt time, which
    /// the report's ISO 8601 dates round to the second).
    public func update(_ report: ProblemReport) throws {
        guard let file = files(in: reportsFolder).first(where: { $0.id == report.id }) else { return }
        try report.exportData().write(to: file.url, options: .atomic)
    }

    public func delete(id: String) {
        for file in files(in: reportsFolder) where file.id == id { try? fm.removeItem(at: file.url) }
    }

    /// Removes every report and the daily metrics; the context timeline stays.
    public func deleteAll() {
        try? fm.removeItem(at: reportsFolder)
        try? fm.removeItem(at: metricsFolder)
    }

    private func write(_ report: ProblemReport) throws {
        let data = try report.exportData()
        let name = "\(Int64(report.receivedAt.timeIntervalSince1970 * 1000))_\(report.id).json"
        try data.write(to: reportsFolder.appendingPathComponent(name), options: .atomic)
    }

    // MARK: Metrics

    /// Keeps one day's metrics. A payload for the same period replaces the earlier one.
    public func add(_ metrics: MetricSummary, receivedAt: Date = .now) throws {
        try prepare(metricsFolder)
        let period = [metrics.timeStampBegin, metrics.timeStampEnd].map { $0.map { String(Int($0.timeIntervalSince1970)) } ?? "-" }
        let id = ReportSignature.fnv1a64(period.joined(separator: "|") + "|" + (metrics.appBuild ?? ""))
        for file in files(in: metricsFolder) where file.id == id { try? fm.removeItem(at: file.url) }
        let name = "\(Int64(receivedAt.timeIntervalSince1970 * 1000))_\(id).json"
        try Self.encoder.encode(metrics).write(to: metricsFolder.appendingPathComponent(name), options: .atomic)
        prune(now: receivedAt)
    }

    /// The kept metrics, newest first.
    public func metrics() -> [MetricSummary] {
        files(in: metricsFolder).sorted { $0.received > $1.received }.compactMap {
            (try? Data(contentsOf: $0.url)).flatMap { try? Self.decoder.decode(MetricSummary.self, from: $0) }
        }
    }

    // MARK: Retention

    /// Drops reports and metrics older than `limits.maxAge`, then the oldest until the rest fit
    /// in `limits.maxBytes`. Returns how many files went.
    @discardableResult
    public func prune(now: Date = .now) -> Int {
        let all = (files(in: reportsFolder) + files(in: metricsFolder)).sorted { $0.received < $1.received }
        let cutoff = now.addingTimeInterval(-limits.maxAge)
        var removed = 0
        var kept: [StoredFile] = []
        for file in all {
            if file.received < cutoff { try? fm.removeItem(at: file.url); removed += 1 } else { kept.append(file) }
        }
        var total = kept.reduce(0) { $0 + $1.size }
        for file in kept where total > limits.maxBytes {
            try? fm.removeItem(at: file.url)
            total -= file.size
            removed += 1
        }
        return removed
    }

    /// Bytes used by reports and metrics.
    public func usedBytes() -> Int {
        (files(in: reportsFolder) + files(in: metricsFolder)).reduce(0) { $0 + $1.size }
    }

    private struct StoredFile {
        var url: URL
        var received: Date
        var id: String
        var size: Int
    }

    private func files(in folder: URL) -> [StoredFile] {
        let urls = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        return urls.compactMap { url in
            guard url.pathExtension == "json" else { return nil }
            let stem = url.deletingPathExtension().lastPathComponent
            guard let sep = stem.firstIndex(of: "_"), let ms = Int64(stem[..<sep]) else { return nil }
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return StoredFile(url: url, received: Date(timeIntervalSince1970: Double(ms) / 1000),
                              id: String(stem[stem.index(after: sep)...]), size: size)
        }
    }

    private static var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.sortedKeys]
        return e
    }

    private static var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }
}
