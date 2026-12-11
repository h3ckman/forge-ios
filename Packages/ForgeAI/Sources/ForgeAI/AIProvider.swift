// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A model that can run Forge's instruction sets (forge D-51): Apple's on-device model, the
/// person's own Claude account, later others. The app holds `any AIProvider` and asks for
/// capabilities, never for a concrete type.
///
/// A provider turns an `AIRequest` into the model's own request format, runs the tool calls
/// the model makes through the request's `AIToolbox`, and returns the output only after
/// `AIRequest.checkedOutput(_:)` has checked it against the instruction set's schema. Adding
/// one (OpenAI, Gemini…) means writing that translation; the instruction sets, tools, checks
/// and evals stay as they are.
public protocol AIProvider: Sendable {
    /// Who answers, for the AI label next to every AI result (forge D-45).
    var label: AIProviderLabel { get }
    /// What the provider can do here and now; `isAvailable` is false when the device or the
    /// setup can't run it, with the reason to show.
    func capabilities() async -> AICapabilities
    /// Runs the feature. Throws `AIError`; honours task cancellation.
    func generate(_ request: AIRequest) async throws -> AIResult
}

extension AIProvider {
    public func generate(instructionSet: InstructionSet, input: JSONValue, assistance: String? = nil,
                         tools: AIToolbox = AIToolbox()) async throws -> AIResult {
        try await generate(AIRequest(instructionSet: instructionSet, input: input, assistance: assistance, tools: tools))
    }

    /// Whether this provider can run `set` now, or why not.
    public func unmetRequirement(for set: InstructionSet) async -> String? {
        let c = await capabilities()
        if !c.isAvailable { return c.unavailableReason ?? "Not available" }
        if set.requires.structuredOutput && !c.structuredOutput { return "Needs structured output" }
        if set.requires.toolCalls && !c.toolCalls { return "Needs tool calls" }
        if set.requires.images && !c.images { return "Needs image input" }
        if c.contextTokens < set.requires.minimumContextTokens { return "Context too small" }
        return nil
    }
}

/// Names the provider on AI results: "AI · Apple on device", "AI · Claude".
public struct AIProviderLabel: Sendable, Hashable, Codable {
    /// Stable id: `apple.on-device`, `anthropic`.
    public var id: String
    /// The provider as people know it: "Apple on device", "Claude".
    public var name: String
    /// The model, when the provider names one: `claude-opus-5-5`.
    public var model: String?
    /// Whether requests leave the device (forge D-24): shown before opting in, and in labels.
    public var leavesDevice: Bool

    /// The key for an instruction set's `providerNotes`: the id's first part (`apple`, `anthropic`, `openai`).
    public var family: String { String(id.split(separator: ".").first ?? Substring(id)) }

    public init(id: String, name: String, model: String? = nil, leavesDevice: Bool) {
        self.id = id
        self.name = name
        self.model = model
        self.leavesDevice = leavesDevice
    }
}

public struct AICapabilities: Sendable, Hashable {
    public var isAvailable: Bool
    /// Why not, in a sentence people can act on ("Turn on Apple Intelligence in Settings").
    public var unavailableReason: String?
    public var contextTokens: Int
    public var toolCalls: Bool
    public var structuredOutput: Bool
    public var images: Bool

    public init(isAvailable: Bool, unavailableReason: String? = nil, contextTokens: Int, toolCalls: Bool,
                structuredOutput: Bool, images: Bool) {
        self.isAvailable = isAvailable
        self.unavailableReason = unavailableReason
        self.contextTokens = contextTokens
        self.toolCalls = toolCalls
        self.structuredOutput = structuredOutput
        self.images = images
    }

    public static func unavailable(_ reason: String) -> AICapabilities {
        AICapabilities(isAvailable: false, unavailableReason: reason, contextTokens: 0, toolCalls: false, structuredOutput: false, images: false)
    }
}

public struct AIRequest: Sendable {
    public var instructionSet: InstructionSet
    /// The input document; it must fit `instructionSet.input`.
    public var input: JSONValue
    /// The AI level (`help`, `lead`), which adds its lines to the instructions.
    public var assistance: String?
    public var tools: AIToolbox
    /// How a feature steers providers that sample under a grammar (small on-device models);
    /// others ignore it.
    public var guidance: AIGuidance?

    public init(instructionSet: InstructionSet, input: JSONValue, assistance: String? = nil, tools: AIToolbox = AIToolbox(),
                guidance: AIGuidance? = nil) {
        self.instructionSet = instructionSet
        self.input = input
        self.assistance = assistance
        self.tools = tools
        self.guidance = guidance
    }

    public var systemPrompt: String { instructionSet.systemPrompt(assistance: assistance) }

    /// The system prompt with a provider family's notes (`AIProviderLabel.family`).
    public func systemPrompt(for provider: AIProviderLabel) -> String {
        instructionSet.systemPrompt(assistance: assistance, provider: provider.family)
    }

    /// The input as the model reads it.
    public var prompt: String { input.text(pretty: true) }

    /// Rejects input that doesn't fit the feature's input schema, before anything is sent.
    public func checkInput() throws {
        let problems = JSONSchema.validate(input, against: instructionSet.input)
        if !problems.isEmpty { throw AIError.invalidInput(problems) }
    }

    /// The model's output, if it fits the output schema.
    public func checkedOutput(_ output: JSONValue) throws -> JSONValue {
        let problems = JSONSchema.validate(output, against: instructionSet.output)
        if !problems.isEmpty { throw AIError.invalidOutput(problems) }
        return output
    }

    /// Parses the model's text as the output document.
    public func checkedOutput(text: String) throws -> JSONValue {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = try? JSONValue.parse(trimmed) else { throw AIError.invalidOutput(["$: not JSON"]) }
        return try checkedOutput(value)
    }
}

/// The prescriptive version of a feature for small models (forge D-51): the app sequences
/// the steps and narrows each reply's schema with what it already knows, so a grammar-
/// constrained model chooses from lists instead of inventing names. Every narrowed schema
/// must accept only documents the instruction set's own schema accepts.
public struct AIGuidance: Sendable {
    /// A tool the model calls before it may answer (`get_template` before proposing values).
    public var firstTool: String?
    /// A narrower input schema for a tool, given the calls so far; `nil` keeps the tool's own.
    public var toolInput: (@Sendable (_ tool: String, _ calls: [AIToolCall]) -> JSONValue?)?
    /// A narrower output schema, given the calls so far; `nil` keeps the set's own.
    public var output: (@Sendable (_ calls: [AIToolCall]) -> JSONValue?)?

    /// Turns an answer in the narrowed form back into the feature's own document, before
    /// the app checks it against the instruction set's schema.
    public var finish: (@Sendable (JSONValue) -> JSONValue)?
    /// The input as the model reads it, after the app's own parsing (units converted).
    public var prepareInput: (@Sendable (JSONValue) -> JSONValue)?

    public init(firstTool: String? = nil, toolInput: (@Sendable (String, [AIToolCall]) -> JSONValue?)? = nil,
                output: (@Sendable ([AIToolCall]) -> JSONValue?)? = nil, finish: (@Sendable (JSONValue) -> JSONValue)? = nil,
                prepareInput: (@Sendable (JSONValue) -> JSONValue)? = nil) {
        self.prepareInput = prepareInput
        self.firstTool = firstTool
        self.toolInput = toolInput
        self.output = output
        self.finish = finish
    }
}

/// The app's side of a feature's tools: one handler per tool name in the instruction set.
/// Handlers are deterministic app code (read a template, convert units); a model can only ask.
public struct AIToolbox: Sendable {
    public typealias Handler = @Sendable (JSONValue) async throws -> JSONValue
    public var handlers: [String: Handler]

    public init(_ handlers: [String: Handler] = [:]) { self.handlers = handlers }

    /// Runs a tool call: checks its input against the tool's schema, then calls the handler.
    /// Failures come back as an error result for the model to read, not a thrown error.
    public func call(_ name: String, input: JSONValue, in set: InstructionSet) async -> AIToolCall {
        guard let tool = set.tools.first(where: { $0.name == name }), let handler = handlers[name] else {
            return AIToolCall(name: name, input: input, output: .string("No tool named \(name)."), isError: true)
        }
        let problems = JSONSchema.validate(input, against: tool.inputSchema)
        guard problems.isEmpty else {
            return AIToolCall(name: name, input: input, output: .string("Invalid input: " + problems.joined(separator: "; ")), isError: true)
        }
        do {
            return AIToolCall(name: name, input: input, output: try await handler(input), isError: false)
        } catch {
            return AIToolCall(name: name, input: input, output: .string(String(describing: error)), isError: true)
        }
    }
}

public struct AIToolCall: Sendable, Hashable, Codable {
    public var name: String
    public var input: JSONValue
    public var output: JSONValue
    public var isError: Bool

    public init(name: String, input: JSONValue, output: JSONValue, isError: Bool) {
        self.name = name
        self.input = input
        self.output = output
        self.isError = isError
    }
}

public struct AIResult: Sendable {
    /// The output document, already checked against the instruction set's output schema.
    public var output: JSONValue
    public var provider: AIProviderLabel
    public var instructionSet: String
    public var instructionSetVersion: Int
    public var toolCalls: [AIToolCall]

    public init(output: JSONValue, provider: AIProviderLabel, request: AIRequest, toolCalls: [AIToolCall] = []) {
        self.output = output
        self.provider = provider
        instructionSet = request.instructionSet.id
        instructionSetVersion = request.instructionSet.version
        self.toolCalls = toolCalls
    }
}

public enum AIError: Error, Sendable, Equatable, CustomStringConvertible {
    /// The provider can't run here (no Apple Intelligence, model still downloading…).
    case unavailable(String)
    /// The provider needs setting up first (no API key).
    case notConfigured
    case invalidInput([String])
    /// The model's answer didn't fit the output schema.
    case invalidOutput([String])
    /// The model or its safety system declined.
    case refused(String?)
    case contextTooLarge
    case authenticationFailed
    case rateLimited
    case service(status: Int, message: String)
    case network(String)
    case cancelled

    public var description: String {
        switch self {
        case .unavailable(let reason): "Unavailable: \(reason)"
        case .notConfigured: "Not set up"
        case .invalidInput(let p): "Invalid input: \(p.joined(separator: "; "))"
        case .invalidOutput(let p): "Invalid output: \(p.joined(separator: "; "))"
        case .refused(let why): "Declined" + (why.map { ": \($0)" } ?? "")
        case .contextTooLarge: "The request is too long for this model"
        case .authenticationFailed: "The API key was not accepted"
        case .rateLimited: "Too many requests; try again shortly"
        case .service(let status, let message): "Service error \(status): \(message)"
        case .network(let message): "Network: \(message)"
        case .cancelled: "Cancelled"
        }
    }
}

/// Where API keys live: the Keychain in the apps (`ForgeAIApple.KeychainKeyStore`), memory in
/// tests. Keys never go in files, logs, defaults or the repo.
public protocol APIKeyStore: Sendable {
    func key(for provider: String) throws -> String?
    func setKey(_ key: String, for provider: String) throws
    func removeKey(for provider: String) throws
}

public final class MemoryKeyStore: APIKeyStore, @unchecked Sendable {
    private let lock = NSLock()
    private var keys: [String: String]

    public init(_ keys: [String: String] = [:]) { self.keys = keys }

    public func key(for provider: String) throws -> String? { lock.withLock { keys[provider] } }
    public func setKey(_ key: String, for provider: String) throws { lock.withLock { keys[provider] = key } }
    public func removeKey(for provider: String) throws { _ = lock.withLock { keys.removeValue(forKey: provider) } }
}

/// A provider that answers with app code: tests, previews, and the evals' CI run, which checks
/// the eval machinery without a model.
public struct StubProvider: AIProvider {
    public let label: AIProviderLabel
    private let available: Bool
    private let respond: @Sendable (AIRequest) async throws -> JSONValue

    public init(label: AIProviderLabel = AIProviderLabel(id: "stub", name: "Stub", leavesDevice: false), available: Bool = true,
                respond: @escaping @Sendable (AIRequest) async throws -> JSONValue) {
        self.label = label
        self.available = available
        self.respond = respond
    }

    public func capabilities() async -> AICapabilities {
        available ? AICapabilities(isAvailable: true, contextTokens: 100_000, toolCalls: true, structuredOutput: true, images: false)
            : .unavailable("Stub turned off")
    }

    public func generate(_ request: AIRequest) async throws -> AIResult {
        guard available else { throw AIError.unavailable("Stub turned off") }
        try request.checkInput()
        try Task.checkCancellation()
        return AIResult(output: try request.checkedOutput(try await respond(request)), provider: label, request: request)
    }
}
