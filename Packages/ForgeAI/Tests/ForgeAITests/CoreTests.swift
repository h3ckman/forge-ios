// SPDX-License-Identifier: MPL-2.0
import ForgeAI
import Foundation
import Testing

@Suite("JSON")
struct JSONTests {
    @Test func parsingKeepsKeyOrderAndRoundTrips() throws {
        let text = #"{"z":1,"a":[true,null,"x\né😀"],"m":{"b":2.5,"a":-3}}"#
        let value = try JSONValue.parse(text)
        #expect(value.objectValue?.keys == ["z", "a", "m"])
        #expect(value["m"]?.objectValue?.keys == ["b", "a"])
        #expect(value["a"]?.arrayValue?[2].stringValue == "x\né😀")
        #expect(try JSONValue.parse(value.text()) == value)
        #expect(try JSONValue.parse(value.text(pretty: true)) == value)
    }

    @Test func rejectsBrokenJSON() {
        #expect(throws: JSONParseError.self) { try JSONValue.parse(#"{"a":}"#) }
        #expect(throws: JSONParseError.self) { try JSONValue.parse("[1,2") }
        #expect(throws: JSONParseError.self) { try JSONValue.parse("{} x") }
    }
}

@Suite("JSON Schema")
struct SchemaTests {
    let schema = try! JSONValue.parse("""
    {"type":"object","additionalProperties":false,"required":["n","kind"],
     "properties":{"n":{"type":"integer","minimum":1,"maximum":4},"kind":{"type":"string","enum":["a","b"]},
       "list":{"type":"array","maxItems":2,"items":{"type":"number"}}}}
    """)

    @Test func acceptsConformingValues() throws {
        #expect(JSONSchema.validate(try JSONValue.parse(#"{"n":2,"kind":"a","list":[1.5]}"#), against: schema) == [])
    }

    @Test func reportsEachProblemWithItsPath() throws {
        let problems = JSONSchema.validate(try JSONValue.parse(#"{"n":2.5,"kind":"c","list":[1,"x",3],"extra":1}"#), against: schema)
        #expect(problems.contains { $0.hasPrefix("$.n: expected integer") })
        #expect(problems.contains { $0.hasPrefix("$.kind:") })
        #expect(problems.contains("$.list: more than 2 items"))
        #expect(problems.contains { $0.hasPrefix("$.list[1]: expected number") })
        #expect(problems.contains("$.extra: not allowed"))
        #expect(JSONSchema.validate(try JSONValue.parse(#"{"n":9}"#), against: schema).sorted() == ["$.kind: missing", "$.n: 9 is above 4"])
    }

    @Test func structuredOutputsFormClosesObjectsAndKeepsLimitsAsText() throws {
        let open = try JSONValue.parse(#"{"type":"object","properties":{"x":{"type":"number","minimum":2,"description":"Width"}}}"#)
        let out = JSONSchema.forStructuredOutputs(open)
        #expect(out["additionalProperties"] == .bool(false))
        #expect(out["properties"]?["x"]?["minimum"] == nil)
        #expect(out["properties"]?["x"]?["description"]?.stringValue == "Width (minimum 2)")
    }
}

@Suite("Filling a template")
struct FillTests {
    let feature = try! FillTemplateFeature.bundled()

    func proposal(_ json: String) -> TemplateProposal { TemplateProposal(json: try! JSONValue.parse(json)) }

    @Test func measurementsAreKeptExactlyAndTheRestDefaults() throws {
        let p = proposal(#"{"templateId":"box-with-lid","fit":"good","parameters":[{"name":"inner_width","number":61.3,"basis":"measured"}],"questions":[],"summary":""}"#)
        let filled = FilledTemplate(template: feature.catalog["box-with-lid"]!, proposal: p, measurementsMM: [61.3])
        #expect(filled["inner_width"]?.value == .number(61.3))
        #expect(filled["inner_width"]?.origin == .measured)
        #expect(filled["inner_depth"]?.origin == .default)
        #expect(filled.adjustments == [])
    }

    @Test func aClaimedMeasurementThatMatchesNothingIsMarkedAsAI() throws {
        let p = proposal(#"{"templateId":"box-with-lid","fit":"good","parameters":[{"name":"inner_width","number":70,"basis":"measured"}],"questions":[],"summary":""}"#)
        let filled = FilledTemplate(template: feature.catalog["box-with-lid"]!, proposal: p, measurementsMM: [61.3])
        #expect(filled["inner_width"]?.origin == .ai)
        #expect(filled["inner_width"]?.origin.isAI == true)
    }

    @Test func outOfRangeValuesAreClampedAndWrongValuesIgnored() throws {
        let p = proposal("""
        {"templateId":"l-bracket","fit":"good","parameters":[
          {"name":"width","number":900,"basis":"inferred"},
          {"name":"holes_per_leg","number":2.6,"basis":"described"},
          {"name":"gusset","option":"yes","basis":"inferred"},
          {"name":"colour","option":"red","basis":"inferred"}],"questions":[],"summary":""}
        """)
        let filled = FilledTemplate(template: feature.catalog["l-bracket"]!, proposal: p)
        #expect(filled["width"]?.value == .number(150))
        #expect(filled["holes_per_leg"]?.value == .number(3))
        #expect(filled["gusset"]?.origin == .default)
        #expect(filled.adjustments.count == 4)
    }

    @Test func rulesBetweenParametersAreReported() {
        let p = proposal(#"{"templateId":"round-spacer","fit":"good","parameters":[{"name":"outer_diameter","number":6,"basis":"described"},{"name":"inner_diameter","number":5.5,"basis":"inferred"}],"questions":[],"summary":""}"#)
        #expect(FilledTemplate(template: feature.catalog["round-spacer"]!, proposal: p).problems.count == 1)
    }

    @Test func toolsReadTemplatesAndConvertUnits() async throws {
        let set = feature.instructionSet
        let template = await feature.tools.call("get_template", input: .object(["id": .string("knob")]), in: set)
        #expect(!template.isError)
        #expect(template.output["id"]?.stringValue == "knob")
        let inch = await feature.tools.call("to_millimeters", input: .object(["value": .number(0.25), "unit": .string("in")]), in: set)
        #expect(inch.output["millimeters"]?.numberValue == 6.35)
        let bad = await feature.tools.call("to_millimeters", input: .object(["value": .number(1), "unit": .string("parsec")]), in: set)
        #expect(bad.isError)
        let missing = await feature.tools.call("get_template", input: .object(["id": .string("teapot")]), in: set)
        #expect(missing.isError)
    }
}
