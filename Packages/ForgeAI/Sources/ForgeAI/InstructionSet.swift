// SPDX-License-Identifier: MPL-2.0
import Foundation

/// One AI feature, written once and run on any provider (forge D-51): its instructions, the
/// tools it may call, the input document it gets, and the output it must fill. Loaded from
/// forge `ai/<id>.json`; the format is `ai/spec/instruction-set.schema.json`.
public struct InstructionSet: Sendable, Hashable {
    public struct Requirements: Sendable, Hashable {
        public var structuredOutput = false
        public var toolCalls = false
        public var images = false
        public var minimumContextTokens = 0
    }

    /// A tool shaped like an MCP tool (`name`, `description`, `inputSchema`), so the same
    /// tools can later be offered to outside assistants over the Model Context Protocol.
    public struct Tool: Sendable, Hashable {
        public var name: String
        public var description: String
        public var inputSchema: JSONValue
    }

    public struct Example: Sendable, Hashable {
        public var input: JSONValue
        public var output: JSONValue
    }

    public var id: String
    public var version: Int
    public var title: String
    public var summary: String
    public var requires: Requirements
    public var instructions: [String]
    /// Lines added per AI level (forge D-45: `help`, `lead`).
    public var assistance: [String: [String]]
    /// Lines for one provider family only (`apple`, `anthropic`, `openai`): its quirks.
    public var providerNotes: [String: [String]]
    public var input: JSONValue
    public var tools: [Tool]
    public var output: JSONValue
    public var examples: [Example]

    public init(json: JSONValue) throws {
        func string(_ key: String) throws -> String {
            guard let s = json[key]?.stringValue else { throw InstructionSetError.missing(key) }
            return s
        }
        func lines(_ value: JSONValue?) -> [String] { value?.arrayValue?.compactMap(\.stringValue) ?? [] }

        guard json["format"]?.numberValue == 1 else { throw InstructionSetError.unsupportedFormat }
        id = try string("id")
        version = Int(json["version"]?.numberValue ?? 1)
        title = try string("title")
        summary = try string("summary")
        let r = json["requires"]
        requires = Requirements(structuredOutput: r?["structuredOutput"]?.boolValue ?? false,
                                toolCalls: r?["toolCalls"]?.boolValue ?? false,
                                images: r?["images"]?.boolValue ?? false,
                                minimumContextTokens: Int(r?["minimumContextTokens"]?.numberValue ?? 0))
        instructions = lines(json["instructions"])
        guard !instructions.isEmpty else { throw InstructionSetError.missing("instructions") }
        assistance = Dictionary(uniqueKeysWithValues: (json["assistance"]?.objectValue ?? JSONObject()).map { ($0.key, lines($0.value)) })
        providerNotes = Dictionary(uniqueKeysWithValues: (json["providerNotes"]?.objectValue ?? JSONObject()).map { ($0.key, lines($0.value)) })
        guard let input = json["input"], let output = json["output"] else { throw InstructionSetError.missing("input/output") }
        self.input = input
        self.output = output
        tools = try (json["tools"]?.arrayValue ?? []).map { tool in
            guard let name = tool["name"]?.stringValue, let description = tool["description"]?.stringValue, let schema = tool["inputSchema"] else {
                throw InstructionSetError.missing("tools[].name/description/inputSchema")
            }
            return Tool(name: name, description: description, inputSchema: schema)
        }
        examples = (json["examples"]?.arrayValue ?? []).compactMap { example in
            guard let input = example["input"], let output = example["output"] else { return nil }
            return Example(input: input, output: output)
        }
    }

    public init(data: Data) throws { try self.init(json: try JSONValue.parse(data)) }

    /// The system instructions: the feature's lines, then the AI level's, then the provider
    /// family's notes.
    public func systemPrompt(assistance level: String?, provider family: String? = nil) -> String {
        (instructions + (level.flatMap { assistance[$0] } ?? []) + (family.flatMap { providerNotes[$0] } ?? [])).joined(separator: "\n\n")
    }

    /// Problems with the set itself: examples that don't fit its own input or output schema.
    public func problems() -> [String] {
        examples.enumerated().flatMap { i, example in
            JSONSchema.validate(example.input, against: input, path: "examples[\(i)].input")
                + JSONSchema.validate(example.output, against: output, path: "examples[\(i)].output")
        }
    }
}

public enum InstructionSetError: Error, Equatable, Sendable {
    case missing(String)
    case unsupportedFormat
    case notFound(String)
}

/// The instruction sets, eval sets and Create templates shipped with the app: a copy of
/// forge's `ai/` and `design/templates/` (`Packages/ForgeAI/sync-content.sh` refreshes it).
public enum ForgeAIContent {
    public static var directory: URL { Bundle.module.resourceURL!.appendingPathComponent("Content", isDirectory: true) }

    public static func instructionSet(_ id: String, in directory: URL = directory) throws -> InstructionSet {
        let url = directory.appendingPathComponent("ai/\(id).json")
        guard let data = try? Data(contentsOf: url) else { throw InstructionSetError.notFound(id) }
        return try InstructionSet(data: data)
    }

    public static func evalSet(_ feature: String, in directory: URL = directory) throws -> EvalSet {
        let url = directory.appendingPathComponent("ai/evals/\(feature).json")
        guard let data = try? Data(contentsOf: url) else { throw InstructionSetError.notFound(feature) }
        return try EvalSet(json: try JSONValue.parse(data))
    }

    /// forge `spec/csg-program.schema.json`.
    public static func csgProgramSchema(in directory: URL = directory) throws -> JSONValue {
        try JSONValue.parse(try Data(contentsOf: directory.appendingPathComponent("spec/csg-program.schema.json")))
    }

    public static func templates(in directory: URL = directory) throws -> TemplateCatalog {
        try TemplateCatalog(data: try Data(contentsOf: directory.appendingPathComponent("templates/create-templates.json")))
    }
}
