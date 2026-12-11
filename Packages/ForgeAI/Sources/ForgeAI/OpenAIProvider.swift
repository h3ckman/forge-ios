// SPDX-License-Identifier: MPL-2.0
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The OpenAI Chat Completions API, and the servers that speak it at another base URL
/// (Azure OpenAI, Ollama, LM Studio, later the hub). Same rules as `AnthropicProvider`: the
/// person's own key from the store, straight to the server they chose, no relay.
///
/// Structured outputs go in `response_format` (`json_schema`, strict) and tools as strict
/// functions. Strict mode wants every property listed in `required`, so optional properties
/// are sent as nullable and the nulls are removed from the answer before the app checks it
/// against the instruction set's own schema.
public struct OpenAIProvider: AIProvider {
    public static let providerID = "openai"
    public static let openAIBaseURL = URL(string: "https://api.openai.com/v1")!

    public let model: String
    public let baseURL: URL
    /// The name in AI labels: "ChatGPT", "Ollama on the hub"…
    public let displayName: String
    /// Where the key lives in the store; local servers often need none.
    public let keyAccount: String
    public let requiresKey: Bool
    /// Whether requests leave the local network (a cloud service) or not (a server at home).
    public let leavesDevice: Bool
    private let keys: any APIKeyStore
    private let http: any HTTPClient
    private let maxToolRounds: Int
    private let maxTokens: Int

    public init(model: String, baseURL: URL = OpenAIProvider.openAIBaseURL, displayName: String = "OpenAI",
                keyAccount: String = OpenAIProvider.providerID, requiresKey: Bool = true, leavesDevice: Bool = true,
                keys: any APIKeyStore, http: any HTTPClient = URLSessionHTTPClient(), maxToolRounds: Int = 6, maxTokens: Int = 16_000) {
        self.model = model
        self.baseURL = baseURL
        self.displayName = displayName
        self.keyAccount = keyAccount
        self.requiresKey = requiresKey
        self.leavesDevice = leavesDevice
        self.keys = keys
        self.http = http
        self.maxToolRounds = maxToolRounds
        self.maxTokens = maxTokens
    }

    public var label: AIProviderLabel { AIProviderLabel(id: Self.providerID, name: displayName, model: model, leavesDevice: leavesDevice) }

    private var key: String? { ((try? keys.key(for: keyAccount)) ?? nil).flatMap { $0.isEmpty ? nil : $0 } }

    public func capabilities() async -> AICapabilities {
        if requiresKey, key == nil { return .unavailable("Add your API key in Settings › AI") }
        return AICapabilities(isAvailable: true, contextTokens: 128_000, toolCalls: true, structuredOutput: true, images: false)
    }

    public func generate(_ request: AIRequest) async throws -> AIResult {
        try request.checkInput()
        let key = self.key
        if requiresKey, key == nil { throw AIError.notConfigured }

        var messages: [JSONValue] = [
            .object(["role": .string("system"), "content": .string(request.systemPrompt(for: label))]),
            .object(["role": .string("user"), "content": .string(request.prompt)]),
        ]
        var calls: [AIToolCall] = []
        for _ in 0...maxToolRounds {
            try Task.checkCancellation()
            let response = try await send(body(for: request, messages: messages), key: key)
            guard let choice = response["choices"]?.arrayValue?.first, let message = choice["message"] else {
                throw AIError.invalidOutput(["$: no answer"])
            }
            if let refusal = message["refusal"]?.stringValue { throw AIError.refused(refusal) }
            switch choice["finish_reason"]?.stringValue {
            case "tool_calls":
                messages.append(message)
                for call in message["tool_calls"]?.arrayValue ?? [] {
                    let name = call["function"]?["name"]?.stringValue ?? ""
                    let input = (call["function"]?["arguments"]?.stringValue).flatMap { try? JSONValue.parse($0) } ?? .null
                    let tool = request.instructionSet.tools.first { $0.name == name }
                    let result = await request.tools.call(name, input: tool.map { JSONSchema.removingNulls(input, schema: $0.inputSchema) } ?? input,
                                                          in: request.instructionSet)
                    calls.append(result)
                    messages.append(.object([
                        "role": .string("tool"),
                        "tool_call_id": call["id"] ?? .null,
                        "content": .string(result.output.stringValue ?? result.output.text()),
                    ]))
                }
            case "length":
                throw AIError.invalidOutput(["$: the answer was cut off"])
            case "content_filter":
                throw AIError.refused(nil)
            default:
                let text = message["content"]?.stringValue ?? ""
                guard let parsed = try? JSONValue.parse(text.trimmingCharacters(in: .whitespacesAndNewlines)) else {
                    throw AIError.invalidOutput(["$: not JSON"])
                }
                let output = try request.checkedOutput(JSONSchema.removingNulls(parsed, schema: request.instructionSet.output))
                return AIResult(output: output, provider: label, request: request, toolCalls: calls)
            }
        }
        throw AIError.invalidOutput(["$: no answer after \(maxToolRounds) rounds of tool calls"])
    }

    func body(for request: AIRequest, messages: [JSONValue]) -> JSONValue {
        var body = JSONObject()
        body["model"] = .string(model)
        body["messages"] = .array(messages)
        // OpenAI's own API names the limit max_completion_tokens; compatible servers know max_tokens.
        body[baseURL == Self.openAIBaseURL ? "max_completion_tokens" : "max_tokens"] = .number(Double(maxTokens))
        if !request.instructionSet.tools.isEmpty {
            body["tools"] = .array(request.instructionSet.tools.map { tool in
                .object([
                    "type": .string("function"),
                    "function": .object([
                        "name": .string(tool.name),
                        "description": .string(tool.description),
                        "parameters": JSONSchema.forStrictMode(tool.inputSchema),
                        "strict": .bool(true),
                    ]),
                ])
            })
        }
        body["response_format"] = .object([
            "type": .string("json_schema"),
            "json_schema": .object([
                "name": .string(request.instructionSet.id.replacingOccurrences(of: ".", with: "_")),
                "schema": JSONSchema.forStrictMode(request.instructionSet.output),
                "strict": .bool(true),
            ]),
        ])
        return .object(body)
    }

    private func send(_ body: JSONValue, key: String?) async throws -> JSONValue {
        var urlRequest = URLRequest(url: baseURL.appendingPathComponent("chat/completions"))
        urlRequest.httpMethod = "POST"
        urlRequest.timeoutInterval = 300
        urlRequest.setValue("application/json", forHTTPHeaderField: "content-type")
        if let key { urlRequest.setValue("Bearer \(key)", forHTTPHeaderField: "authorization") }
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

extension JSONSchema {
    /// The schema as OpenAI's strict mode takes it: `forStructuredOutputs`, plus every
    /// property listed in `required`, the optional ones made nullable.
    public static func forStrictMode(_ schema: JSONValue) -> JSONValue {
        strict(forStructuredOutputs(schema))
    }

    private static func strict(_ schema: JSONValue) -> JSONValue {
        guard case .object(var s) = schema else { return schema }
        if let items = s["items"] { s["items"] = strict(items) }
        if let choices = s["anyOf"]?.arrayValue { s["anyOf"] = .array(choices.map(strict)) }
        if case .object(let properties)? = s["properties"] {
            let required = Set(s["required"]?.arrayValue?.compactMap(\.stringValue) ?? [])
            s["properties"] = .object(JSONObject(properties.map { name, child in
                (name, required.contains(name) ? strict(child) : nullable(strict(child)))
            }))
            s["required"] = .array(properties.keys.map(JSONValue.string))
        }
        return .object(s)
    }

    private static func nullable(_ schema: JSONValue) -> JSONValue {
        guard case .object(var s) = schema else { return schema }
        if var choices = s["anyOf"]?.arrayValue {
            choices.append(.object(["type": .string("null")]))
            s["anyOf"] = .array(choices)
            return .object(s)
        }
        if let type = s["type"]?.stringValue { s["type"] = .array([.string(type), .string("null")]) }
        if var options = s["enum"]?.arrayValue { options.append(.null); s["enum"] = .array(options) }
        return .object(s)
    }

    /// Drops `null` values the schema doesn't require: how strict-mode providers answer for
    /// a field they leave out.
    public static func removingNulls(_ value: JSONValue, schema: JSONValue) -> JSONValue {
        switch value {
        case .object(let object):
            let properties = schema["properties"]?.objectValue ?? JSONObject()
            let required = Set(schema["required"]?.arrayValue?.compactMap(\.stringValue) ?? [])
            return .object(JSONObject(object.compactMap { key, child in
                if child == .null, !required.contains(key) { return nil }
                return (key, properties[key].map { removingNulls(child, schema: $0) } ?? child)
            }))
        case .array(let items):
            let itemSchema = schema["items"] ?? .null
            return .array(items.map { removingNulls($0, schema: itemSchema) })
        default:
            return value
        }
    }
}
