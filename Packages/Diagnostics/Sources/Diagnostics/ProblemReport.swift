// SPDX-License-Identifier: MPL-2.0
import Foundation

/// One diagnostic as the app keeps it: what happened, when, a signature, the app's context at
/// the time, and the diagnostic's own JSON. It is also the file people send
/// (`spec/problem-report.schema.json` in forge-ios).
public struct ProblemReport: Sendable, Hashable, Codable, Identifiable {
    public static let formatVersion = 1

    public var format: Int
    /// Stable across deliveries of the same diagnostic, so a payload delivered twice (MetricKit
    /// can, and `pastDiagnosticPayloads` repeats recent ones) is kept once.
    public var id: String
    public var receivedAt: Date
    /// When it happened, as near as MetricKit says: the payload's end time.
    public var occurredAt: Date?
    public var signature: ReportSignature
    public var summary: ReportSummary
    /// `summary` in English, written into the file for whoever reads it on our side.
    public var title: String
    public var context: DiagnosticsContext?
    public var diagnostic: Diagnostic
    /// The person has looked at it (the list marks new ones).
    public var seen: Bool
    /// When the person last sent it, if ever.
    public var sentAt: Date?

    public init(diagnostic: Diagnostic, payloadBegin: Date?, payloadEnd: Date?, context: DiagnosticsContext?, receivedAt: Date = .now) {
        format = Self.formatVersion
        self.diagnostic = diagnostic
        self.receivedAt = receivedAt
        occurredAt = payloadEnd ?? payloadBegin
        signature = ReportSignature(diagnostic)
        self.context = context
        summary = ReportSummary(diagnostic, context: context)
        title = summary.english
        seen = false
        sentAt = nil
        let stamp = (payloadEnd ?? payloadBegin).map { String(Int($0.timeIntervalSince1970)) } ?? "-"
        id = "\(diagnostic.kind.rawValue)-" + ReportSignature.fnv1a64(stamp + "|" + diagnostic.raw.prettyPrinted())
    }

    /// The report as people send it: pretty JSON, sorted keys.
    public func exportData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    public static func decode(_ data: Data) throws -> ProblemReport {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(ProblemReport.self, from: data)
    }

    /// A plain-text version for the body of an email or an issue: the summary, the context and
    /// the top frames, in English for whoever reads it on our side.
    public var plainText: String {
        var lines = [title, ""]
        func add(_ label: String, _ value: String?) { if let value, !value.isEmpty { lines.append("\(label): \(value)") } }
        add("When", occurredAt.map { ISO8601DateFormatter().string(from: $0) })
        add("Kind", diagnostic.kind.rawValue)
        add("Signature", signature.value)
        add("Version", [diagnostic.metadata.appVersion ?? context?.appVersion, (diagnostic.metadata.appBuild ?? context?.appBuild).map { "(\($0))" }].compactMap { $0 }.joined(separator: " "))
        add("Device", diagnostic.metadata.deviceType ?? context?.deviceModel)
        add("OS", diagnostic.metadata.osVersion ?? context?.osVersion)
        add("Screen", context?.screen?.rawValue)
        add("Connector", context?.connector?.rawValue)
        add("Demo mode", context.map { $0.demoMode ? "on" : "off" })
        if diagnostic.kind == .crash {
            add("Exception", [CrashNames.exception(diagnostic.exceptionType), CrashNames.signal(diagnostic.signal)].compactMap { $0 }.joined(separator: " / "))
            add("Termination", diagnostic.terminationReason)
            add("Objective-C exception", diagnostic.exceptionReason.map { [$0.name, $0.composedMessage].compactMap { $0 }.joined(separator: ": ") })
        }
        lines.append("")
        lines.append("Top frames:")
        for (i, f) in diagnostic.topFrames.prefix(15).enumerated() {
            let offset = diagnostic.offset(of: f).map { "0x" + String($0, radix: 16) } ?? "?"
            lines.append("\(i)  \(f.binaryName ?? "?")  \(f.binaryUUID?.uuidString ?? "-")  +\(offset)")
        }
        return lines.joined(separator: "\n")
    }

    /// A file name for sending: `Thingforge-crash-2026-12-12-1a2b3c4d.json`.
    public var fileName: String {
        let day = (occurredAt ?? receivedAt).formatted(.iso8601.year().month().day())
        return "Thingforge-\(diagnostic.kind.rawValue)-\(day)-\(signature.value.prefix(8)).json"
    }
}

/// What a report says in one line, as data. The app turns it into words from its String
/// Catalog ("Thingforge stopped responding for 4.2 s on Prepare"); `english` is the same
/// sentence for reports read on our side.
public struct ReportSummary: Sendable, Hashable, Codable {
    public var kind: DiagnosticKind
    public var screen: ContextTag?
    /// Seconds: the hang, the launch, or the CPU time.
    public var duration: Double?
    public var bytesWritten: Double?
    public var cause: CrashCause?
    /// "EXC_BAD_ACCESS / SIGSEGV".
    public var crashName: String?
    /// Whether the top frames are in the app's own code (`nil` when the context doesn't know
    /// the app's binaries).
    public var inOwnCode: Bool?

    public init(_ d: Diagnostic, context: DiagnosticsContext?) {
        kind = d.kind
        screen = context?.screen
        switch d.kind {
        case .hang, .appLaunch: duration = d.duration
        case .cpuException: duration = d.cpuTime
        case .diskWriteException: bytesWritten = d.bytesWritten
        case .crash:
            cause = CrashNames.cause(d)
            let name = [CrashNames.exception(d.exceptionType), CrashNames.signal(d.signal)].compactMap { $0 }
            crashName = name.isEmpty ? nil : name.joined(separator: " / ")
        }
        if let context, context.appBinaryUUID != nil {
            inOwnCode = d.topFrames.prefix(ReportSignature.frameCount).contains { context.isOwnBinary($0.binaryUUID) }
        }
    }

    public var english: String {
        let on = screen.map { " on \(Self.screenName($0))" } ?? ""
        let seconds = duration.map { String(format: "%.1f s", $0) }
        switch kind {
        case .crash:
            let how = crashName.map { " (\($0))" } ?? ""
            return "Thingforge quit unexpectedly\(on)\(how)"
        case .hang:
            return "Thingforge stopped responding" + (seconds.map { " for \($0)" } ?? "") + on
        case .appLaunch:
            return "Thingforge took " + (seconds ?? "too long") + " to launch"
        case .cpuException:
            return "Thingforge used a lot of processor time" + (seconds.map { " (\($0) of CPU)" } ?? "") + on
        case .diskWriteException:
            let size = bytesWritten.map { " (\(ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file)))" } ?? ""
            return "Thingforge wrote a lot to storage\(size)"
        }
    }

    /// "prepare" → "Prepare", "printer.doctor" → "Printer Doctor".
    static func screenName(_ tag: ContextTag) -> String {
        tag.rawValue.split(whereSeparator: { ".-_".contains($0) }).map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }
}
