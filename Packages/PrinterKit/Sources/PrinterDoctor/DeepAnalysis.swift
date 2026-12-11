// SPDX-License-Identifier: MPL-2.0
import Foundation

/// The seam for AI "deep analysis" of a printer's logs (forge D-50's second layer, through
/// D-51's providers). Nothing here calls a model: an app plugs in an interpreter built on
/// its AI provider. The model gets the findings and the log lines around their evidence,
/// anonymized, never the whole log, and must cite lines for every claim.
public protocol LogInterpreting: Sendable {
    func interpret(_ request: DeepAnalysisRequest) async throws -> DeepAnalysisAnswer
}

/// What an interpreter is given.
public struct DeepAnalysisRequest: Sendable, Equatable {
    /// The person's question, or nil for "explain these findings".
    public var question: String?
    public var findings: [Finding]
    public var jobs: [JobEnd]
    /// The lines around each finding's evidence, anonymized.
    public var excerpts: [LogExcerpt]

    /// Builds a request from a diagnosis and the logs it read: up to `context` lines
    /// around each evidence range, at most `maximumLines` in all, anonymized.
    public init(question: String?, diagnosis: Diagnosis, logs: [LogDocument], context: Int = 5, maximumLines: Int = 400,
                anonymizer: Anonymizer = Anonymizer()) {
        self.question = question
        findings = diagnosis.findings
        jobs = diagnosis.jobs
        var excerpts: [LogExcerpt] = []
        var budget = maximumLines
        let ranges = diagnosis.findings.flatMap(\.evidence)
        for range in ranges where budget > 0 {
            guard let document = logs.first(where: { $0.name == range.file && $0.source == range.source }) else { continue }
            let lower = max(1, range.lines.lowerBound - context)
            let upper = min(document.lines.count, range.lines.upperBound + context, lower + budget - 1)
            guard lower <= upper else { continue }
            if let last = excerpts.last, last.file == range.file, last.lines.overlaps(lower...upper) { continue }
            let text = document.lines(in: lower...upper).map(anonymizer.anonymize)
            excerpts.append(LogExcerpt(source: range.source, file: range.file, lines: lower...upper, text: text))
            budget -= text.count
        }
        self.excerpts = excerpts
    }
}

/// Lines from a log, with where they came from.
public struct LogExcerpt: Sendable, Equatable {
    public var source: LogSource
    public var file: String
    public var lines: ClosedRange<Int>
    public var text: [String]
}

/// An interpreter's answer. Apps label it as AI and name the provider (D-45, D-51).
public struct DeepAnalysisAnswer: Sendable, Equatable {
    public var text: String
    /// The lines the answer relies on; each must fall inside the request's excerpts.
    public var citations: [LogRange]
    /// Which provider made it, for the label.
    public var provider: String

    public init(text: String, citations: [LogRange], provider: String) {
        self.text = text
        self.citations = citations
        self.provider = provider
    }
}
