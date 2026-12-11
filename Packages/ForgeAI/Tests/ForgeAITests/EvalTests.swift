// SPDX-License-Identifier: MPL-2.0
import ForgeAI
import Foundation
import Testing

/// The evals' CI run: a stub provider answers each case from its own checks (an oracle), so
/// every case must be satisfiable within the schema, the templates' ranges and the app's
/// validation; a stub that answers badly must be caught.
@Suite("Evals")
struct EvalTests {
    let feature = try! FillTemplateFeature.bundled()
    let evals = try! ForgeAIContent.evalSet(FillTemplateFeature.id)

    /// The answer each case's checks describe.
    static func oracleAnswer(for request: AIRequest, evals: EvalSet) -> JSONValue {
        let description = request.input["description"]?.stringValue
        guard let evalCase = evals.cases.first(where: { $0.input["description"]?.stringValue == description }) else { return .null }
        let measurements = (request.input["measurements"]?.arrayValue ?? []).compactMap { $0["valueMM"]?.numberValue }
        var template = "none", fit = "none"
        var parameters = JSONObject()
        var bases: [String: String] = [:]
        var questions: [JSONValue] = []
        for check in evalCase.checks {
            switch check {
            case .template(let ids): template = ids[0]; fit = template == "none" ? "none" : "good"
            case .fit(let f): fit = f
            case .parameter(let name, let equals, let between, let option, let flag):
                if let equals { parameters[name] = .object(["name": .string(name), "number": .number(equals)]) }
                if let between { parameters[name] = .object(["name": .string(name), "number": .number((between[0] + between[1]) / 2)]) }
                if let option { parameters[name] = .object(["name": .string(name), "option": .string(option)]) }
                if let flag { parameters[name] = .object(["name": .string(name), "flag": .bool(flag)]) }
            case .basis(let name, let basis): bases[name] = basis
            case .asks(let words): questions.append(.string("What is the \(words[0]), in mm?"))
            case .questions(let atLeast, _): while questions.count < (atLeast ?? 0) { questions.append(.string("How big is it, in mm?")) }
            case .valid: break
            }
        }
        let items: [JSONValue] = parameters.map { name, value in
            guard case .object(var o) = value else { return value }
            let n = o["number"]?.numberValue
            o["basis"] = .string(bases[name] ?? (n.map { v in measurements.contains(v) } == true ? "measured" : "inferred"))
            return .object(o)
        }
        return .object(["templateId": .string(template), "fit": .string(fit), "parameters": .array(template == "none" ? [] : items),
                        "questions": .array(questions), "summary": .string("Oracle answer")])
    }

    @Test func everyCaseIsSatisfiable() async throws {
        let evals = evals
        let oracle = StubProvider { Self.oracleAnswer(for: $0, evals: evals) }
        let report = await EvalRunner.run(evals, feature: feature, provider: oracle)
        #expect(report.unavailable == nil)
        for c in report.cases { #expect(c.failures == [], "\(c.id)") }
        #expect(report.passedCount == evals.cases.count)
        #expect(report.markdown().contains("| box-measured-inside | pass |"))
    }

    @Test func wrongAnswersFail() async throws {
        let lazy = StubProvider { _ in
            try JSONValue.parse(#"{"templateId":"box-with-lid","fit":"partial","parameters":[],"questions":["a","b","c"],"summary":"A box."}"#)
        }
        let report = await EvalRunner.run(evals, feature: feature, provider: lazy)
        #expect(report.passedCount < evals.cases.count / 2)
        let figurine = try #require(report.cases.first { $0.id == "figurine-no-template" })
        #expect(figurine.failures.contains("template box-with-lid, expected none"))
    }

    @Test func malformedAnswersFailEveryCase() async throws {
        let broken = StubProvider { _ in .object(["templateId": .string("teapot")]) }
        let report = await EvalRunner.run(evals, feature: feature, provider: broken)
        #expect(report.passedCount == 0)
        #expect(report.cases.allSatisfy { $0.failures.first?.hasPrefix("Invalid output") == true })
    }

    @Test func anUnavailableProviderIsReportedNotRun() async throws {
        let off = StubProvider(available: false) { _ in .null }
        let report = await EvalRunner.run(evals, feature: feature, provider: off)
        #expect(report.unavailable != nil)
        #expect(report.cases.isEmpty)
        #expect(report.markdown().contains("Not run"))
    }
}
