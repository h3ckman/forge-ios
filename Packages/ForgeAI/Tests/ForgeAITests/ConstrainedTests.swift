// SPDX-License-Identifier: MPL-2.0
import ForgeAI
import Foundation
import Testing

@Suite("GBNF from JSON Schema")
struct GBNFTests {
    @Test func objectsKeepSchemaOrderWithOptionalMembers() throws {
        let schema = try JSONValue.parse("""
        {"type":"object","required":["name","basis"],"properties":{
          "name":{"type":"string"},"number":{"type":"number","minimum":0},"basis":{"enum":["measured","default"]},"note":{"type":"string"}}}
        """)
        let text = GBNF(schema: schema).text
        #expect(text.hasPrefix("root ::= \"{\" ws "))
        // Required members in order with leading commas; optional ones wrapped.
        #expect(text.contains(#"root ::= "{" ws "\"name\"" ws ":" ws string (","#))
        #expect(text.contains(#"("," ws "\"number\"" ws ":" ws unsigned-number)?"#))
        #expect(text.contains(#""," ws "\"basis\"" ws ":" ws root-basis"#))
        #expect(text.contains(#"root-basis ::= "\"measured\"" | "\"default\"""#))
        // Only the primitives that are used.
        #expect(text.contains("string ::="))
        #expect(text.contains("char ::="))
        #expect(!text.contains("boolean ::="))
        #expect(!text.contains("object-any ::="))
    }

    @Test func allOptionalObjectsAllowAnySubsetInOrder() throws {
        let schema = try JSONValue.parse(#"{"type":"object","properties":{"a":{"type":"boolean"},"b":{"type":"integer"}}}"#)
        let text = GBNF(schema: schema).text
        #expect(text.contains(#"(("\"a\"" ws ":" ws boolean ("," ws "\"b\"" ws ":" ws integer)?) | ("\"b\"" ws ":" ws integer))?"#))
    }

    @Test func arraysAreBoundedAndConstantsAreLiterals() throws {
        let schema = try JSONValue.parse(#"{"type":"array","maxItems":3,"items":{"const":"x"}}"#)
        #expect(GBNF(schema: schema).text.contains(#"root ::= "[" ws ("\"x\"" ("," ws "\"x\""){0,2})? ws "]""#))
        let one = try JSONValue.parse(#"{"type":"array","minItems":1,"items":{"type":"string","maxLength":4}}"#)
        #expect(GBNF(schema: one).text.contains(#"root-item ::= "\"" char{0,4} "\"""#))
    }

    @Test func literalsEscapeQuotesAndControls() {
        #expect(GBNF.literal("a\"b\\c\n") == #""a\"b\\c\n""#)
    }

    @Test func everyShippedSchemaBecomesAGrammar() throws {
        for id in [FillTemplateFeature.id, CSGProgramFeature.id] {
            let set = try ForgeAIContent.instructionSet(id)
            let grammar = ConstrainedToolLoop.grammar(for: AIRequest(instructionSet: set, input: .object([:])), tools: true)
            #expect(grammar.text.hasPrefix("root ::= "))
            for tool in set.tools { #expect(grammar.text.contains("call-\(tool.name.replacingOccurrences(of: "_", with: "-"))")) }
            // Every rule a body refers to is defined.
            let defined = Set(grammar.rules.map(\.name))
            for rule in grammar.rules {
                let unquoted = rule.body.replacingOccurrences(of: #""([^"\\]|\\.)*""#, with: " ", options: .regularExpression)
                    .replacingOccurrences(of: #"\[([^\]\\]|\\.)*\]"#, with: " ", options: .regularExpression)
                for word in unquoted.split(whereSeparator: { !($0.isLetter || $0.isNumber || $0 == "-") }) where word.first?.isLetter == true {
                    #expect(defined.contains(String(word)), "\(rule.name) uses undefined \(word)")
                }
            }
        }
    }
}

/// Replies with scripted text and keeps each call's messages and grammar.
final class ScriptedModel: ConstrainedTextModel, @unchecked Sendable {
    private let lock = NSLock()
    private var replies: [String]
    private(set) var calls: [(messages: [ChatMessage], grammar: GBNF)] = []

    init(_ replies: [String]) { self.replies = replies }

    func complete(_ messages: [ChatMessage], grammar: GBNF, maxTokens: Int, onText: @Sendable (String) -> Void) async throws -> String {
        let reply = lock.withLock {
            calls.append((messages, grammar))
            return replies.removeFirst()
        }
        onText(reply)
        return reply
    }
}

@Suite("Grammar-constrained tool loop")
struct ConstrainedToolLoopTests {
    let label = AIProviderLabel(id: "forge.on-device", name: "Forge on-device model", model: "Test", leavesDevice: false)

    @Test func readsTheTemplateFirstThenAnswersForThatTemplateOnly() async throws {
        let feature = try FillTemplateFeature.bundled()
        let input = feature.input(description: "A spacer for an M5 bolt, 10 mm long", measurements: [])
        let answer = #"{"answer":{"templateId":"round-spacer","fit":"good","parameters":[{"name":"outer_diameter","number":10,"basis":"default"},{"name":"inner_diameter","number":5.5,"basis":"inferred"},{"name":"height","number":12,"basis":"described"}],"questions":[],"summary":"A 12 mm spacer for an M5 bolt."}}"#
        let model = ScriptedModel([#"{"tool":"get_template","input":{"id":"round-spacer"}}"#, answer])
        let result = try await ConstrainedToolLoop().run(feature.request(input), on: model, label: label)

        #expect(result.output["templateId"] == .string("round-spacer"))
        // Entries left at the default are dropped; the template's defaults apply.
        #expect(result.output["parameters"]?.arrayValue?.compactMap { $0["name"]?.stringValue } == ["inner_diameter", "height"])
        #expect(result.toolCalls.map(\.name) == ["get_template"])
        #expect(result.provider.model == "Test")
        // Round one may only read a template, by an id from the catalogue.
        let first = model.calls[0].grammar.text
        #expect(!first.contains("answer"))
        #expect(first.contains(#""\"round-spacer\"""#))
        // Round two answers with that template's parameter names, or calls another tool.
        let second = model.calls[1].grammar.text
        #expect(second.contains(#""\"height\"""#))
        #expect(!second.contains(#""\"hook_width\"""#))
        #expect(second.contains("call-to-millimeters"))
        // The template came back to the model, and its own reply stayed as sampled.
        #expect(model.calls[1].messages.last?.content.hasPrefix("Result of get_template:") == true)
        #expect(model.calls[1].messages.dropLast().last == ChatMessage(.assistant, #"{"tool":"get_template","input":{"id":"round-spacer"}}"#))
    }

    @Test func narrowedSchemaAcceptsOnlyWhatTheFullSchemaAccepts() throws {
        let feature = try FillTemplateFeature.bundled()
        let read = AIToolCall(name: "get_template", input: .object(["id": .string("wall-hook")]), output: .null, isError: false)
        let narrowed = try #require(feature.guidance.output?([read]))
        let names = try #require(feature.catalog["wall-hook"]).parameters.map(\.name)
        let good = try JSONValue.parse(#"{"templateId":"wall-hook","fit":"good","parameters":[{"name":"reach","number":40,"basis":"described"}],"questions":[],"summary":"A hook."}"#)
        // The grammar walks the template's parameters in order.
        let grammar = GBNF(schema: narrowed).text
        let positions = names.compactMap { grammar.range(of: "\"\\\"\($0)\\\"\"")?.lowerBound }
        #expect(positions.count == names.count && positions == positions.sorted())
        #expect(JSONSchema.validate(good, against: feature.instructionSet.output).isEmpty)
        let invented = try JSONValue.parse(#"{"templateId":"wall-hook","fit":"good","parameters":[{"name":"hook_length","number":40,"basis":"described"}],"questions":[],"summary":"A hook."}"#)
        #expect(!JSONSchema.validate(invented, against: narrowed).isEmpty)
        let otherTemplate = try JSONValue.parse(#"{"templateId":"knob","fit":"good","parameters":[],"questions":[],"summary":"A knob."}"#)
        #expect(!JSONSchema.validate(otherTemplate, against: narrowed).isEmpty)
    }

    @Test func aRepeatedCallIsAnsweredOnceAndTheLastRoundMustAnswer() async throws {
        let feature = try FillTemplateFeature.bundled()
        let input = feature.input(description: "a knob", measurements: [])
        let call = #"{"tool":"get_template","input":{"id":"knob"}}"#
        let model = ScriptedModel([call, call, #"{"answer":{"templateId":"knob","fit":"good","parameters":[],"questions":[],"summary":"A knob."}}"#])
        let result = try await ConstrainedToolLoop(maxToolRounds: 2).run(feature.request(input), on: model, label: label)
        #expect(result.toolCalls.count == 1)
        #expect(model.calls[2].messages.last?.content.contains("already called get_template") == true)
        #expect(!model.calls[2].grammar.text.contains("call-get-template"))
    }

    @Test func aCutOffReplyIsInvalidOutput() async throws {
        let feature = try FillTemplateFeature.bundled()
        let model = ScriptedModel([#"{"tool":"get_template","input":{"id":"knob"}}"#, #"{"answer":{"templateId":"kn"#])
        await #expect(throws: AIError.self) {
            _ = try await ConstrainedToolLoop().run(feature.request(feature.input(description: "a knob", measurements: [])), on: model, label: label)
        }
    }

    @Test func noFitMeansNoTemplate() throws {
        let feature = try FillTemplateFeature.bundled()
        let answer = try JSONValue.parse(#"{"templateId":"box-with-lid","fit":"none","parameters":[{"name":"wall","number":2,"basis":"default"}],"questions":[],"summary":"A dragon."}"#)
        let finished = try #require(feature.guidance.finish?(answer))
        #expect(finished["templateId"] == .string("none"))
        #expect(finished["parameters"] == .array([]))
    }

    @Test func withoutToolsOnlyTheAnswerIsAllowed() throws {
        let feature = try FillTemplateFeature.bundled()
        let request = feature.request(feature.input(description: "x", measurements: []))
        let grammar = ConstrainedToolLoop.grammar(for: request, tools: false)
        #expect(grammar.text.hasPrefix("root ::= answer"))
    }
}

@Suite("Lengths in words")
struct LengthsTests {
    @Test func convertsInchesFeetAndCentimetersAndLeavesTheRest() {
        #expect(Lengths.annotatingMillimeters(in: "A coat hook, about 1 inch wide") == "A coat hook, about 1 inch (25.4 mm) wide")
        #expect(Lengths.annotatingMillimeters(in: "a 3/4\" dowel and a 1 1/2 in. pipe") == "a 3/4\" (19.05 mm) dowel and a 1 1/2 in. (38.1 mm) pipe")
        #expect(Lengths.annotatingMillimeters(in: "2 ft long, 4.5cm thick") == "2 ft (609.6 mm) long, 4.5cm (45 mm) thick")
        #expect(Lengths.annotatingMillimeters(in: "fits 2 in the box, 12 mm off the panel") == "fits 2 in the box, 12 mm off the panel")
    }
}
