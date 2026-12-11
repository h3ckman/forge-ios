// SPDX-License-Identifier: MPL-2.0
import ForgeAI
import Foundation
import Testing

@Suite("CSG programs")
struct CSGTests {
    let feature = try! CSGProgramFeature.bundled()

    func program(_ json: String) -> JSONValue { try! JSONValue.parse(json) }

    @Test func theFeatureFillsExactlyTheSpecsProgramSchema() throws {
        guard case .object(var spec) = try ForgeAIContent.csgProgramSchema() else { Issue.record("no schema"); return }
        for key in ["$schema", "$id", "title", "description"] { spec[key] = nil }
        #expect(feature.instructionSet.output["properties"]?["program"] == .object(spec))
        #expect(feature.instructionSet.tools.first?.inputSchema["properties"]?["program"] == .object(spec))
        #expect(feature.instructionSet.problems() == [])
    }

    @Test func theExamplesPassTheChecker() throws {
        for (i, example) in feature.instructionSet.examples.enumerated() {
            let result = feature.check(example.output, input: example.input)
            #expect(result.problems == [], "example \(i)")
            #expect(result.warnings == [], "example \(i)")
        }
        let bracket = feature.check(feature.instructionSet.examples[0].output, input: feature.instructionSet.examples[0].input)
        #expect(bracket.bounds?.size == [40, 30, 40])
        let scan = feature.check(feature.instructionSet.examples[1].output, input: feature.instructionSet.examples[1].input)
        #expect(scan.bounds?.min[2] == 0)
        #expect(scan.bounds?.size == [42, 38, 69])
        #expect(scan.root?.children.first?.children.first?.op == .mesh)
    }

    @Test func expressionsUseParametersAndNothingElse() throws {
        let p = ["width": 40.0, "wall": 2]
        #expect(try CSGExpression.evaluate("width - 2 * wall", parameters: p) == 36)
        #expect(try CSGExpression.evaluate("-(width + wall) / 2", parameters: p) == -21)
        #expect(try CSGExpression.evaluate(" 1.5*wall ", parameters: p) == 3)
        #expect(throws: CSGExpression.Failure.self) { try CSGExpression.evaluate("height * 2", parameters: p) }
        #expect(throws: CSGExpression.Failure.self) { try CSGExpression.evaluate("width / (wall - 2)", parameters: p) }
        #expect(throws: CSGExpression.Failure.self) { try CSGExpression.evaluate("exit()", parameters: p) }
        #expect(throws: CSGExpression.Failure.self) { try CSGExpression.evaluate("(width", parameters: p) }
    }

    @Test func structuralProblemsAreFound() {
        let result = CSGChecker.check(program("""
        {"units":"mm","parameters":[{"name":"w","value":10,"min":20,"description":"Width"},{"name":"Bad Name","value":1,"description":"x"}],
         "nodes":[
          {"id":"a","op":"box","size":["w","w","q"]},
          {"id":"a","op":"sphere"},
          {"id":"cut","op":"difference","children":["a"]},
          {"id":"loop","op":"union","children":["loop2"]},
          {"id":"loop2","op":"translate","vector":[0,0,0],"children":["loop"]},
          {"id":"m","op":"mesh","path":"x.stl","sha256":"nothex"},
          {"id":"root","op":"union","children":["cut","loop","m","ghost"]}],
         "root":"root"}
        """))
        let text = result.problems.joined(separator: "\n")
        #expect(text.contains("w = 10 is below its min 20"))
        #expect(text.contains("lower_snake_case"))
        #expect(text.contains("Node id a is used twice"))
        #expect(text.contains("no parameter named q"))
        #expect(text.contains("needs a body and at least one thing to remove"))
        #expect(text.contains("lead back to it"))
        #expect(text.contains("SHA-256"))
        #expect(text.contains("no node ghost"))
        #expect(result.root == nil)
    }

    @Test func partsMustFitTheBedAndSitOnIt() {
        let tall = CSGChecker.check(program(#"{"units":"mm","parameters":[],"nodes":[{"id":"shelf","op":"box","size":[300,200,900]}],"root":"shelf"}"#))
        #expect(tall.problems.contains { $0.contains("doesn't fit the bed") })
        let floating = CSGChecker.check(program("""
        {"units":"mm","parameters":[],"nodes":[{"id":"b","op":"box","size":[10,10,10]},{"id":"up","op":"translate","vector":[0,0,5],"children":["b"]}],"root":"up"}
        """))
        #expect(floating.problems == [])
        #expect(floating.warnings.contains { $0.contains("should sit on z = 0") })
    }

    @Test func boundsFollowTransforms() {
        let result = CSGChecker.check(program("""
        {"units":"mm","parameters":[],"nodes":[
          {"id":"c","op":"cylinder","radius":5,"height":20},
          {"id":"lay","op":"rotate","vector":[0,90,0],"children":["c"]},
          {"id":"lift","op":"translate","vector":[0,0,5],"children":["lay"]},
          {"id":"big","op":"resize","size":[0,0,20],"children":["lift"]}],"root":"big"}
        """))
        #expect(result.problems == [])
        #expect(result.bounds?.size == [40, 20, 20])
    }

    @Test func meshesMustMatchTheProjectsFiles() {
        let input = feature.input(description: "x", measurements: [],
                                  meshes: [.init(path: "scan.stl", sha256: String(repeating: "a", count: 64), sizeMM: [10, 10, 10])])
        let output = JSONValue.object(["program": program("""
        {"units":"mm","parameters":[],"nodes":[{"id":"s","op":"mesh","path":"scan.stl","sha256":"\(String(repeating: "b", count: 64))"}],"root":"s"}
        """), "questions": .array([]), "summary": .string("")])
        #expect(feature.check(output, input: input).problems.contains { $0.contains("the file changed") })
    }

    @Test func checkProgramIsTheModelsView() async throws {
        let example = feature.instructionSet.examples[0]
        let call = await feature.request(example.input).tools.call("check_program", input: .object(["program": example.output["program"]!]), in: feature.instructionSet)
        #expect(!call.isError)
        #expect(call.output["passes"] == .bool(true))
        #expect(call.output["boundingBoxMM"]?["size"] == .array([.number(40), .number(30), .number(40)]))
    }

    @Test func evalCasesFitTheInputSchemaAndTheJudgeReadsEveryCheck() throws {
        let evals = try ForgeAIContent.evalSet(CSGProgramFeature.id)
        #expect(evals.cases.count >= 8)
        let answer = feature.instructionSet.examples[0].output
        for evalCase in evals.cases {
            let input = feature.completing(evalCase.input)
            #expect(JSONSchema.validate(input, against: feature.instructionSet.input) == [], "\(evalCase.id)")
            let (failures, _) = feature.judge(answer, input: input, checks: evalCase.rawChecks)
            #expect(!failures.contains { $0.hasPrefix("unknown check") }, "\(evalCase.id)")
        }
    }

    @Test func aStubRunsTheEvalSet() async throws {
        let evals = try ForgeAIContent.evalSet(CSGProgramFeature.id)
        let bracket = feature.instructionSet.examples[0].output
        let report = await EvalRunner.run(evals, feature: feature, provider: StubProvider { _ in bracket })
        #expect(report.cases.count == evals.cases.count)
        // The bracket is a valid part, so only the cases' own checks fail.
        let figurine = try #require(report.cases.first { $0.id == "scan-flat-base" })
        #expect(figurine.failures.contains("doesn't use the mesh captures/2026-12-10T1532/model.stl"))
        #expect(report.cases.allSatisfy { !$0.failures.contains { $0.hasPrefix("Invalid output") } })
    }
}
