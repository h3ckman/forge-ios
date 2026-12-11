// SPDX-License-Identifier: MPL-2.0
import ForgeAI
import ForgeAIApple
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing

/// Answers with recorded Messages API responses, in order, and keeps the requests.
final class RecordedHTTP: HTTPClient, @unchecked Sendable {
    private let lock = NSLock()
    private var responses: [(Int, String)]
    private(set) var requests: [URLRequest] = []

    init(_ responses: [(Int, String)]) { self.responses = responses }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try Task.checkCancellation()
        let (status, body) = lock.withLock {
            requests.append(request)
            return responses.removeFirst()
        }
        return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }

    func body(_ index: Int) throws -> JSONValue { try JSONValue.parse(requests[index].httpBody ?? Data()) }
}

@Suite("Claude provider")
struct AnthropicProviderTests {
    let feature = try! FillTemplateFeature.bundled()
    let keys = MemoryKeyStore([AnthropicProvider.providerID: "sk-test-not-a-real-key"])
    let answer = #"{"templateId":"round-spacer","fit":"good","parameters":[{"name":"height","number":12,"basis":"described"}],"questions":[],"summary":"A 12 mm spacer."}"#

    var input: JSONValue { feature.input(description: "Spacer for an M5 bolt, 12 mm tall", measurements: []) }

    func endTurn(_ text: String) -> String {
        JSONValue.object(["stop_reason": .string("end_turn"), "content": .array([.object(["type": .string("text"), "text": .string(text)])])]).text()
    }

    @Test func sendsTheInstructionSetAndRunsToolCalls() async throws {
        let toolUse = """
        {"stop_reason":"tool_use","content":[{"type":"thinking","thinking":"","signature":"sig"},
          {"type":"tool_use","id":"toolu_1","name":"get_template","input":{"id":"round-spacer"}}]}
        """
        let http = RecordedHTTP([(200, toolUse), (200, endTurn(answer))])
        let provider = AnthropicProvider(keys: keys, http: http)
        let result = try await provider.generate(feature.request(input))

        #expect(result.output["templateId"]?.stringValue == "round-spacer")
        #expect(result.provider.name == "Claude")
        #expect(result.provider.leavesDevice)
        #expect(result.toolCalls.map(\.name) == ["get_template"])

        let request = http.requests[0]
        #expect(request.url == AnthropicProvider.endpoint)
        #expect(request.value(forHTTPHeaderField: "x-api-key") == "sk-test-not-a-real-key")
        #expect(request.value(forHTTPHeaderField: "anthropic-version") != nil)
        let first = try http.body(0)
        #expect(first["model"]?.stringValue == AnthropicProvider.defaultModel)
        let schema = first["output_config"]?["format"]?["schema"]
        #expect(schema?["additionalProperties"] == .bool(false))
        #expect(schema?["properties"]?["parameters"]?["maxItems"] == nil)
        #expect(first["tools"]?.arrayValue?.map { $0["name"]?.stringValue } == ["get_template", "to_millimeters"])
        #expect(first["system"]?.arrayValue?.first?["text"]?.stringValue?.contains("AI level: Help") == true)

        // The second request carries the assistant turn back unchanged and the tool's result.
        let messages = try http.body(1)["messages"]?.arrayValue ?? []
        #expect(messages.count == 3)
        #expect(messages[1]["content"]?.arrayValue?.first?["type"]?.stringValue == "thinking")
        let toolResult = messages[2]["content"]?.arrayValue?.first
        #expect(toolResult?["tool_use_id"]?.stringValue == "toolu_1")
        #expect(toolResult?["content"]?.stringValue?.contains("outer_diameter") == true)
    }

    @Test func rejectsOutputThatDoesNotFitTheSchema() async throws {
        let http = RecordedHTTP([(200, endTurn(#"{"templateId":"teapot"}"#))])
        await #expect(throws: AIError.self) { try await AnthropicProvider(keys: keys, http: http).generate(feature.request(input)) }
    }

    @Test func mapsErrorsAndStopReasons() async throws {
        let cases: [((Int, String), AIError)] = [
            ((401, #"{"type":"error","error":{"type":"authentication_error","message":"invalid x-api-key"}}"#), .authenticationFailed),
            ((429, #"{"type":"error","error":{"type":"rate_limit_error","message":"slow down"}}"#), .rateLimited),
            ((529, #"{"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}"#), .service(status: 529, message: "Overloaded")),
            ((200, #"{"stop_reason":"refusal","stop_details":{"type":"refusal","explanation":"no"},"content":[]}"#), .refused("no")),
        ]
        for (response, expected) in cases {
            let provider = AnthropicProvider(keys: keys, http: RecordedHTTP([response]))
            do {
                _ = try await provider.generate(feature.request(input))
                Issue.record("expected \(expected)")
            } catch let error as AIError {
                #expect(error == expected)
            }
        }
    }

    @Test func needsAKeyAndSaysSo() async throws {
        let provider = AnthropicProvider(keys: MemoryKeyStore(), http: RecordedHTTP([]))
        #expect(await provider.capabilities().isAvailable == false)
        await #expect(throws: AIError.notConfigured) { try await provider.generate(feature.request(input)) }
        #expect(await provider.unmetRequirement(for: feature.instructionSet) != nil)
    }

    @Test func checksInputBeforeSendingAnything() async throws {
        let http = RecordedHTTP([])
        await #expect(throws: AIError.self) {
            try await AnthropicProvider(keys: keys, http: http).generate(feature.request(.object(["description": .number(3)])))
        }
        #expect(http.requests.isEmpty)
    }

    @Test func cancellationStopsTheRequest() async throws {
        let provider = AnthropicProvider(keys: keys, http: RecordedHTTP([(200, endTurn(answer))]))
        let task = Task { try await provider.generate(feature.request(input)) }
        task.cancel()
        await #expect(throws: (any Error).self) { try await task.value }
    }
}

@Suite("On-device provider")
struct OnDeviceProviderTests {
    /// On a device or Mac with Apple Intelligence this runs the feature for real; elsewhere
    /// (CI runners, older OSes) it checks that the provider says why it can't.
    @Test func runsOrExplainsWhyNot() async throws {
        #if canImport(FoundationModels)
        guard #available(macOS 27.0, iOS 27.0, *) else { return }
        let provider = OnDeviceProvider()
        #expect(!provider.label.leavesDevice)
        let capabilities = await provider.capabilities()
        guard capabilities.isAvailable else {
            #expect(capabilities.unavailableReason?.isEmpty == false)
            return
        }
        let feature = try FillTemplateFeature.bundled()
        let report = await EvalRunner.run(try ForgeAIContent.evalSet(FillTemplateFeature.id), feature: feature, provider: provider)
        print(report.markdown())
        // Every answer must at least be well formed; the score itself goes in the report.
        #expect(report.cases.allSatisfy { !$0.failures.contains { $0.hasPrefix("Invalid output") } })
        #endif
    }
}
