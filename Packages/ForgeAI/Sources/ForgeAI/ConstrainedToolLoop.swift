// SPDX-License-Identifier: MPL-2.0
import Foundation

/// One message of a chat, as a local runtime formats it with its model's chat template.
public struct ChatMessage: Sendable, Hashable, Codable {
    public enum Role: String, Sendable, Hashable, Codable { case system, user, assistant }
    public var role: Role
    public var content: String

    public init(_ role: Role, _ content: String) {
        self.role = role
        self.content = content
    }
}

/// A model that runs here and samples under a grammar: Forge's own model in llama.cpp on
/// iOS, the same model file on Android later (forge D-51). It knows nothing of features or
/// tools; `ConstrainedToolLoop` drives it.
public protocol ConstrainedTextModel: Sendable {
    /// Completes the chat with the assistant's next message, which `grammar` constrains.
    /// Calls `onText` with each piece as it's sampled. Honours task cancellation.
    func complete(_ messages: [ChatMessage], grammar: GBNF, maxTokens: Int,
                  onText: @Sendable (String) -> Void) async throws -> String
}

/// What a local run reports while it works: text as it streams, and tool calls as the app runs them.
public enum LocalGenerationEvent: Sendable {
    case text(String)
    case toolCall(AIToolCall)
}

/// Runs an instruction set on a `ConstrainedTextModel` with tools, without relying on the
/// model's own tool-call format: every reply is one JSON object the grammar allows, either
/// `{"tool": name, "input": …}` (the input fits that tool's schema) or `{"answer": …}` (the
/// instruction set's output). The app runs each tool call and answers in the next message.
///
/// Small models get the prescriptive version of a feature (D-51): the protocol in plain
/// words, the set's worked examples, a bounded number of tool rounds, a repeated call
/// answered once, and after the last round a grammar that only allows the answer.
public struct ConstrainedToolLoop: Sendable {
    public var maxToolRounds: Int
    public var maxTokensPerReply: Int
    /// How many of the instruction set's examples go into the prompt.
    public var examples: Int

    public init(maxToolRounds: Int = 4, maxTokensPerReply: Int = 1024, examples: Int = 2) {
        self.maxToolRounds = maxToolRounds
        self.maxTokensPerReply = maxTokensPerReply
        self.examples = examples
    }

    public func run(_ request: AIRequest, on model: any ConstrainedTextModel, label: AIProviderLabel,
                    onEvent: @Sendable (LocalGenerationEvent) -> Void = { _ in }) async throws -> AIResult {
        try request.checkInput()
        let set = request.instructionSet
        var messages = [ChatMessage(.system, systemPrompt(request, label: label)), ChatMessage(.user, (request.guidance?.prepareInput?(request.input) ?? request.input).text(pretty: true))]
        var calls: [AIToolCall] = []
        var seen: Set<String> = []

        for round in 0...maxToolRounds {
            try Task.checkCancellation()
            let toolsAllowed = round < maxToolRounds && !set.tools.isEmpty
            let first = round == 0 ? request.guidance?.firstTool.flatMap { name in set.tools.contains { $0.name == name } ? name : nil } : nil
            let grammar = Self.grammar(for: request, calls: calls, tools: toolsAllowed, only: first)
            let text = try await model.complete(messages, grammar: grammar, maxTokens: maxTokensPerReply) { onEvent(.text($0)) }
            guard let reply = try? JSONValue.parse(text.trimmingCharacters(in: .whitespacesAndNewlines)) else {
                throw AIError.invalidOutput(["$: not JSON (the reply may have been cut off)"])
            }
            if let answer = reply["answer"] {
                let document = request.guidance?.finish?(answer) ?? answer
                return AIResult(output: try request.checkedOutput(document), provider: label, request: request, toolCalls: calls)
            }
            guard let name = reply["tool"]?.stringValue else { throw AIError.invalidOutput(["$: neither a tool call nor an answer"]) }
            let input = reply["input"] ?? .object([:])
            // The reply as sampled, so the next round's prompt extends this one token for token.
            messages.append(ChatMessage(.assistant, text.trimmingCharacters(in: .whitespacesAndNewlines)))
            let key = name + "\u{0}" + input.text()
            if !seen.insert(key).inserted {
                messages.append(ChatMessage(.user, "You already called \(name) with that input; its result is above. Now reply with {\"answer\": …}."))
                continue
            }
            let call = await request.tools.call(name, input: input, in: set)
            calls.append(call)
            onEvent(.toolCall(call))
            let result = call.output.stringValue ?? call.output.text()
            messages.append(ChatMessage(.user, (call.isError ? "Tool \(name) failed: " : "Result of \(name):\n") + result))
        }
        throw AIError.invalidOutput(["$: no answer after \(maxToolRounds) rounds of tool calls"])
    }

    /// The grammar of one reply: a call to any tool, or the answer; only `only` when given.
    /// Schemas come from the request's guidance where it narrows them.
    public static func grammar(for request: AIRequest, calls: [AIToolCall] = [], tools: Bool, only: String? = nil) -> GBNF {
        let set = request.instructionSet
        var alternatives: [(name: String, schema: JSONValue)] = []
        if tools {
            for tool in set.tools where only == nil || only == tool.name {
                let input = request.guidance?.toolInput?(tool.name, calls) ?? tool.inputSchema
                alternatives.append((name: "call-\(tool.name)", schema: .object([
                    "type": .string("object"),
                    "properties": .object(["tool": .object(["const": .string(tool.name)]), "input": input]),
                    "required": .array([.string("tool"), .string("input")]),
                ])))
            }
        }
        if alternatives.isEmpty || only == nil {
            alternatives.append((name: "answer", schema: .object([
                "type": .string("object"),
                "properties": .object(["answer": request.guidance?.output?(calls) ?? set.output]),
                "required": .array([.string("answer")]),
            ])))
        }
        return GBNF(anyOf: alternatives)
    }

    /// The feature's instructions, then how to reply, the tools, and worked examples.
    func systemPrompt(_ request: AIRequest, label: AIProviderLabel) -> String {
        let set = request.instructionSet
        var lines = [request.systemPrompt(for: label), "", "How to reply: one JSON object and nothing else."]
        if !set.tools.isEmpty {
            lines += [
                "To use a tool, reply {\"tool\": \"<name>\", \"input\": {…}}; the result comes back in the next message. Use a tool only when the instructions call for it.",
                "When you have what you need, reply {\"answer\": {…}} with the finished document.",
                "",
                "Tools:",
            ]
            for tool in set.tools {
                lines.append("- \(tool.name): \(tool.description) Input: \(Self.sketch(tool.inputSchema))")
            }
        } else {
            lines.append("Reply {\"answer\": {…}} with the finished document.")
        }
        let examples = set.examples.prefix(self.examples)
        if !examples.isEmpty {
            lines += ["", "Examples of finished answers:"]
            for example in examples {
                lines += ["Input: \(example.input.text())", "Reply: {\"answer\":\(example.output.text())}"]
            }
        }
        return lines.joined(separator: "\n")
    }

    /// A short description of a schema's shape for the prompt: `{"id": string}`.
    static func sketch(_ schema: JSONValue) -> String {
        if let options = schema["enum"]?.arrayValue { return options.map { $0.text() }.joined(separator: "|") }
        switch schema["type"]?.stringValue {
        case "object":
            let required = Set(schema["required"]?.arrayValue?.compactMap(\.stringValue) ?? [])
            let members = (schema["properties"]?.objectValue ?? JSONObject()).map { key, child in
                "\"\(key)\"\(required.contains(key) ? "" : "?"): \(sketch(child))"
            }
            return "{" + members.joined(separator: ", ") + "}"
        case "array": return "[" + sketch(schema["items"] ?? .null) + "]"
        case let type?: return type
        default: return "any"
        }
    }
}
