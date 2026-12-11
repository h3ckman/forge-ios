// SPDX-License-Identifier: MPL-2.0
import Foundation

/// One feature's eval set (forge `ai/evals/<feature>.json`, format `ai/spec/eval-set.schema.json`):
/// inputs and checks on the structured output, run against every provider so we know what
/// each one handles (forge D-51), like the slicer conformance kit.
public struct EvalSet: Sendable, Hashable {
    public struct Case: Sendable, Hashable, Identifiable {
        public var id: String
        public var assistance: String?
        public var input: JSONValue
        public var checks: [Check]
    }

    public enum Check: Sendable, Hashable {
        case valid
        case template(anyOf: [String])
        case fit(String)
        case parameter(name: String, equals: Double?, between: [Double]?, option: String?, flag: Bool?)
        case basis(name: String, is: String)
        case questions(atLeast: Int?, atMost: Int?)
        case asks(anyOf: [String])
    }

    public var feature: String
    public var assistance: String
    public var cases: [Case]

    public init(json: JSONValue) throws {
        guard json["format"]?.numberValue == 1, let feature = json["feature"]?.stringValue else { throw InstructionSetError.unsupportedFormat }
        self.feature = feature
        assistance = json["assistance"]?.stringValue ?? "help"
        cases = try (json["cases"]?.arrayValue ?? []).map { c in
            guard let id = c["id"]?.stringValue, let input = c["input"] else { throw InstructionSetError.missing("cases[].id/input") }
            return Case(id: id, assistance: c["assistance"]?.stringValue, input: input,
                        checks: try (c["checks"]?.arrayValue ?? []).map(Check.init(json:)))
        }
    }
}

extension EvalSet.Check {
    init(json: JSONValue) throws {
        let strings = { (key: String) in json[key]?.arrayValue?.compactMap(\.stringValue) ?? [] }
        let int = { (key: String) in json[key]?.numberValue.map { Int($0) } }
        switch json["check"]?.stringValue {
        case "valid": self = .valid
        case "template": self = .template(anyOf: strings("anyOf"))
        case "fit": self = .fit(json["is"]?.stringValue ?? "")
        case "parameter":
            self = .parameter(name: json["name"]?.stringValue ?? "", equals: json["equals"]?.numberValue,
                              between: json["between"]?.arrayValue?.compactMap(\.numberValue),
                              option: json["option"]?.stringValue, flag: json["flag"]?.boolValue)
        case "basis": self = .basis(name: json["name"]?.stringValue ?? "", is: json["is"]?.stringValue ?? "")
        case "questions": self = .questions(atLeast: int("atLeast"), atMost: int("atMost"))
        case "asks": self = .asks(anyOf: strings("anyOf"))
        default: throw InstructionSetError.missing("checks[].check: \(json["check"]?.text() ?? "nothing")")
        }
    }

    /// Why `proposal` fails this check, or `nil` if it passes.
    func failure(_ proposal: TemplateProposal, filled: FilledTemplate?) -> String? {
        switch self {
        case .valid:
            return filled?.problems.first
        case .template(let ids):
            return ids.contains(proposal.templateID) ? nil : "template \(proposal.templateID), expected \(ids.joined(separator: " or "))"
        case .fit(let fit):
            return proposal.fit == fit ? nil : "fit \(proposal.fit), expected \(fit)"
        case .parameter(let name, let equals, let between, let option, let flag):
            guard let value = proposal.parameter(name)?.value else { return "\(name) not proposed" }
            if let equals, abs((value.number ?? .nan) - equals) > 0.01 || value.number == nil {
                return "\(name) = \(describe(value)), expected \(JSONValue.format(equals))"
            }
            if let between, between.count == 2 {
                guard let n = value.number, n >= between[0], n <= between[1] else {
                    return "\(name) = \(describe(value)), expected \(JSONValue.format(between[0]))–\(JSONValue.format(between[1]))"
                }
            }
            if let option, value != .option(option) { return "\(name) = \(describe(value)), expected \(option)" }
            if let flag, value != .flag(flag) { return "\(name) = \(describe(value)), expected \(flag)" }
            return nil
        case .basis(let name, let basis):
            guard let p = proposal.parameter(name) else { return "\(name) not proposed" }
            return p.basis.rawValue == basis ? nil : "\(name) basis \(p.basis.rawValue), expected \(basis)"
        case .questions(let atLeast, let atMost):
            let n = proposal.questions.count
            if let atLeast, n < atLeast { return "\(n) questions, expected at least \(atLeast)" }
            if let atMost, n > atMost { return "\(n) questions, expected at most \(atMost)" }
            return nil
        case .asks(let words):
            let text = proposal.questions.joined(separator: " ").lowercased()
            return words.contains { text.contains($0.lowercased()) } ? nil : "no question mentions \(words.joined(separator: " or "))"
        }
    }

    private func describe(_ value: ParameterValue) -> String {
        switch value {
        case .number(let n): JSONValue.format(n)
        case .option(let s): s
        case .flag(let b): String(b)
        }
    }
}

/// Runs an eval set against a provider and reports what passed.
public enum EvalRunner {
    public static func run(_ set: EvalSet, feature: FillTemplateFeature, provider: any AIProvider,
                           now: @Sendable () -> Date = Date.init) async -> EvalReport {
        var report = EvalReport(feature: set.feature, instructionSetVersion: feature.instructionSet.version,
                                provider: provider.label, date: now(), cases: [])
        if let unmet = await provider.unmetRequirement(for: feature.instructionSet) {
            report.unavailable = unmet
            return report
        }
        for evalCase in set.cases {
            let started = now()
            let input = feature.completing(evalCase.input)
            let measurements = (input["measurements"]?.arrayValue ?? []).compactMap { $0["valueMM"]?.numberValue }
            var result = EvalReport.CaseResult(id: evalCase.id, passed: false, failures: [])
            do {
                let answer = try await provider.generate(feature.request(input, assistance: evalCase.assistance ?? set.assistance))
                let (proposal, filled) = feature.fill(answer.output, measurementsMM: measurements)
                result.output = answer.output
                result.toolCalls = answer.toolCalls.map(\.name)
                result.adjustments = filled?.adjustments ?? []
                if proposal.templateID != "none", filled == nil { result.failures.append("unknown template \(proposal.templateID)") }
                for check in [.valid] + evalCase.checks {
                    if let failure = check.failure(proposal, filled: filled) { result.failures.append(failure) }
                }
            } catch {
                result.failures.append(String(describing: error))
            }
            result.passed = result.failures.isEmpty
            result.seconds = now().timeIntervalSince(started)
            report.cases.append(result)
        }
        return report
    }
}

public struct EvalReport: Sendable, Codable {
    public struct CaseResult: Sendable, Codable {
        public var id: String
        public var passed: Bool
        public var failures: [String]
        public var adjustments: [String] = []
        public var toolCalls: [String] = []
        public var output: JSONValue?
        public var seconds: Double = 0
    }

    public var feature: String
    public var instructionSetVersion: Int
    public var provider: AIProviderLabel
    public var date: Date
    /// Set when the provider couldn't run the feature at all.
    public var unavailable: String?
    public var cases: [CaseResult]

    public var passedCount: Int { cases.filter(\.passed).count }

    /// A report file like the slicer conformance kit's.
    public func markdown() -> String {
        var lines = [
            "# AI eval: \(feature) v\(instructionSetVersion)",
            "",
            "- Provider: \(provider.name)\(provider.model.map { " (`\($0)`)" } ?? "")",
            "- Date: \(ISO8601DateFormatter().string(from: date))",
        ]
        if let unavailable {
            lines += ["- Not run: \(unavailable)"]
            return lines.joined(separator: "\n") + "\n"
        }
        lines += ["- Passed: \(passedCount) of \(cases.count)", "", "| Case | Result | Seconds | Tools | Notes |", "|---|---|---|---|---|"]
        for c in cases {
            let notes = (c.failures + c.adjustments.map { "adjusted: \($0)" }).joined(separator: "; ").replacingOccurrences(of: "|", with: "\\|")
            lines.append("| \(c.id) | \(c.passed ? "pass" : "fail") | \(String(format: "%.1f", c.seconds)) | \(c.toolCalls.joined(separator: ", ")) | \(notes) |")
        }
        lines += ["", "## Outputs", ""]
        for c in cases {
            lines += ["### \(c.id)", "", "```json", c.output?.text(pretty: true) ?? "(none)", "```", ""]
        }
        return lines.joined(separator: "\n")
    }
}
