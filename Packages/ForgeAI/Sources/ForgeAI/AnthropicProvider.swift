// SPDX-License-Identifier: MPL-2.0
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Claude through the person's own Anthropic API key (forge D-51, "your own account").
/// Requests go from the device straight to `api.anthropic.com` (forge D-24: opt-in, and the
/// app says so); Forge never sees, relays or logs the key. The key is read from the store for
/// each request and only ever put in the `x-api-key` header.
///
/// Messages API: the instruction set's output schema goes in `output_config.format` (JSON
/// outputs) and its tools as client tools; the loop runs tool calls through the request's
/// toolbox until the model answers.
public struct AnthropicProvider: AIProvider {
    public static let providerID = "anthropic"
    public static let defaultModel = "claude-opus-5-5"
    public static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    static let apiVersion = "2026-10-21"
    /// Server-side fallback on a safety decline, routed by the API itself (`fallbacks: "default"`).
    static let fallbackBeta = "server-side-fallback-2026-07-01"

    public let model: String
    private let keys: any APIKeyStore
    private let http: any HTTPClient
    private let maxToolRounds: Int
    private let maxTokens: Int

    public init(model: String = AnthropicProvider.defaultModel, keys: any APIKeyStore, http: any HTTPClient = URLSessionHTTPClient(),
                maxToolRounds: Int = 6, maxTokens: Int = 16_000) {
        self.model = model
        self.keys = keys
        self.http = http
        self.maxToolRounds = maxToolRounds
        self.maxTokens = maxTokens
    }

    public var label: AIProviderLabel { AIProviderLabel(id: Self.providerID, name: "Claude", model: model, leavesDevice: true) }

    public func capabilities() async -> AICapabilities {
        guard hasKey else { return .unavailable("Add your Anthropic API key in Settings › AI") }
        return AICapabilities(isAvailable: true, contextTokens: 1_000_000, toolCalls: true, structuredOutput: true, images: true)
    }

    private var hasKey: Bool { ((try? keys.key(for: Self.providerID)) ?? nil)?.isEmpty == false }

    public func generate(_ request: AIRequest) async throws -> AIResult {
        try request.checkInput()
        guard let key = try keys.key(for: Self.providerID), !key.isEmpty else { throw AIError.notConfigured }

        var messages: [JSONValue] = [.object(["role": .string("user"), "content": .string(request.prompt)])]
        var calls: [AIToolCall] = []
        for _ in 0...maxToolRounds {
            try Task.checkCancellation()
            let response = try await send(body(for: request, messages: messages), key: key)
            switch response["stop_reason"]?.stringValue {
            case "tool_use":
                let content = response["content"] ?? .array([])
                var results: [JSONValue] = []
                for block in content.arrayValue ?? [] where block["type"]?.stringValue == "tool_use" {
                    let call = await request.tools.call(block["name"]?.stringValue ?? "", input: block["input"] ?? .null, in: request.instructionSet)
                    calls.append(call)
                    results.append(.object([
                        "type": .string("tool_result"),
                        "tool_use_id": block["id"] ?? .null,
                        "content": .string(call.output.stringValue ?? call.output.text()),
                        "is_error": .bool(call.isError),
                    ]))
                }
                // The assistant turn goes back unchanged (thinking blocks included); every
                // tool result goes in one user turn.
                messages.append(.object(["role": .string("assistant"), "content": content]))
                messages.append(.object(["role": .string("user"), "content": .array(results)]))
            case "refusal":
                throw AIError.refused(response["stop_details"]?["explanation"]?.stringValue)
            case "max_tokens":
                throw AIError.invalidOutput(["$: the answer was cut off"])
            case "model_context_window_exceeded":
                throw AIError.contextTooLarge
            default:
                let text = (response["content"]?.arrayValue ?? [])
                    .filter { $0["type"]?.stringValue == "text" }
                    .compactMap { $0["text"]?.stringValue }
                    .joined()
                return AIResult(output: try request.checkedOutput(text: text), provider: label, request: request, toolCalls: calls)
            }
        }
        throw AIError.invalidOutput(["$: no answer after \(maxToolRounds) rounds of tool calls"])
    }

    /// The request body. Stable for a given request, so the prompt cache can reuse it.
    func body(for request: AIRequest, messages: [JSONValue]) -> JSONValue {
        var body = JSONObject()
        body["model"] = .string(model)
        body["max_tokens"] = .number(Double(maxTokens))
        body["system"] = .array([.object([
            "type": .string("text"),
            "text": .string(request.systemPrompt(for: label)),
            "cache_control": .object(["type": .string("ephemeral")]),
        ])])
        if !request.instructionSet.tools.isEmpty {
            body["tools"] = .array(request.instructionSet.tools.map { tool in
                .object([
                    "name": .string(tool.name),
                    "description": .string(tool.description),
                    "input_schema": JSONSchema.forStructuredOutputs(tool.inputSchema),
                    "strict": .bool(true),
                ])
            })
        }
        body["messages"] = .array(messages)
        body["output_config"] = .object([
            "format": .object(["type": .string("json_schema"), "schema": JSONSchema.forStructuredOutputs(request.instructionSet.output)]),
            "effort": .string("medium"),
        ])
        body["fallbacks"] = .string("default")
        return .object(body)
    }

    private func send(_ body: JSONValue, key: String) async throws -> JSONValue {
        var urlRequest = URLRequest(url: Self.endpoint)
        urlRequest.httpMethod = "POST"
        urlRequest.timeoutInterval = 300
        urlRequest.setValue("application/json", forHTTPHeaderField: "content-type")
        urlRequest.setValue(key, forHTTPHeaderField: "x-api-key")
        urlRequest.setValue(Self.apiVersion, forHTTPHeaderField: "anthropic-version")
        urlRequest.setValue(Self.fallbackBeta, forHTTPHeaderField: "anthropic-beta")
        urlRequest.httpBody = body.encoded()

        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await http.send(urlRequest)
        } catch is CancellationError {
            throw AIError.cancelled
        } catch let error as URLError where error.code == .cancelled {
            throw AIError.cancelled
        } catch {
            throw AIError.network((error as? URLError)?.localizedDescription ?? String(describing: type(of: error)))
        }
        let json = try? JSONValue.parse(data)
        let message = json?["error"]?["message"]?.stringValue ?? HTTPURLResponse.localizedString(forStatusCode: response.statusCode)
        switch response.statusCode {
        case 200: return json ?? .null
        case 401, 403: throw AIError.authenticationFailed
        case 413: throw AIError.contextTooLarge
        case 429: throw AIError.rateLimited
        default: throw AIError.service(status: response.statusCode, message: message)
        }
    }
}

/// Sends one HTTP request; tests substitute recorded responses.
public protocol HTTPClient: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

/// URLSession with an ephemeral configuration: no cookies, cache or credentials on disk.
public struct URLSessionHTTPClient: HTTPClient {
    private let session: URLSession

    public init(session: URLSession = URLSession(configuration: .ephemeral)) { self.session = session }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (data, http)
    }
}
