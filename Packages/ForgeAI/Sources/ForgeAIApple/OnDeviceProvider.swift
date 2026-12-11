// SPDX-License-Identifier: MPL-2.0
import ForgeAI
import Foundation
#if canImport(FoundationModels)
import FoundationModels

/// Apple's on-device model through Foundation Models: the default provider (forge D-51,
/// D-24): free, private, nothing leaves the device. The output schema becomes a guided-
/// generation schema, so the model can only produce the document's shape; the instruction
/// set's tools become Foundation Models tools that call the request's toolbox.
@available(iOS 27.0, macOS 27.0, visionOS 27.0, *)
public struct OnDeviceProvider: AIProvider {
    public static let providerID = "apple.on-device"

    public init() {}

    public var label: AIProviderLabel { AIProviderLabel(id: Self.providerID, name: "Apple on device", leavesDevice: false) }

    public func capabilities() async -> AICapabilities {
        let model = SystemLanguageModel.default
        switch model.availability {
        case .available:
            return AICapabilities(isAvailable: true, contextTokens: model.contextSize, toolCalls: true, structuredOutput: true, images: false)
        case .unavailable(let reason):
            return .unavailable(Self.explanation(reason))
        @unknown default:
            return .unavailable("Apple's on-device model isn't available")
        }
    }

    static func explanation(_ reason: SystemLanguageModel.Availability.UnavailableReason) -> String {
        switch reason {
        case .deviceNotEligible: "This device can't run Apple's on-device model"
        case .appleIntelligenceNotEnabled: "Turn on Apple Intelligence in Settings to use on-device AI"
        case .modelNotReady: "Apple's on-device model is still downloading; try again later"
        @unknown default: "Apple's on-device model isn't available"
        }
    }

    public func generate(_ request: AIRequest) async throws -> AIResult {
        try request.checkInput()
        let model = SystemLanguageModel.default
        if case .unavailable(let reason) = model.availability { throw AIError.unavailable(Self.explanation(reason)) }

        let recorder = ToolCallRecorder()
        let tools: [any FoundationModels.Tool] = try request.instructionSet.tools.map { spec in
            BridgedTool(name: spec.name, description: spec.description,
                        parameters: try GenerationSchema(root: GuidedSchema.dynamic(spec.inputSchema, name: spec.name), dependencies: [])) { input in
                let call = await request.tools.call(spec.name, input: input, in: request.instructionSet)
                await recorder.append(call)
                return call.output.stringValue ?? call.output.text()
            }
        }
        let schema: GenerationSchema
        do {
            schema = try GenerationSchema(root: GuidedSchema.dynamic(request.instructionSet.output, name: "Output"), dependencies: [])
        } catch {
            throw AIError.invalidInput(["output schema: \(error)"])
        }
        let session = LanguageModelSession(model: model, tools: tools, instructions: request.systemPrompt(for: label))
        do {
            let response = try await session.respond(to: request.prompt, schema: schema, options: GenerationOptions(temperature: 0))
            let output = try request.checkedOutput(text: response.content.jsonString)
            return AIResult(output: output, provider: label, request: request, toolCalls: await recorder.calls)
        } catch let error as AIError {
            throw error
        } catch is CancellationError {
            throw AIError.cancelled
        } catch let error as LanguageModelError {
            switch error {
            case .contextSizeExceeded: throw AIError.contextTooLarge
            case .guardrailViolation, .refusal: throw AIError.refused(error.localizedDescription)
            case .rateLimited: throw AIError.rateLimited
            default: throw AIError.unavailable(error.localizedDescription)
            }
        } catch let error as SystemLanguageModel.Error {
            throw AIError.unavailable(error.localizedDescription)
        } catch {
            throw AIError.invalidOutput([error.localizedDescription])
        }
    }
}

/// An instruction-set tool as a Foundation Models tool.
@available(iOS 27.0, macOS 27.0, visionOS 27.0, *)
private struct BridgedTool: FoundationModels.Tool {
    typealias Arguments = GeneratedContent
    typealias Output = String

    let name: String
    let description: String
    let parameters: GenerationSchema
    let run: @Sendable (JSONValue) async -> String

    init(name: String, description: String, parameters: GenerationSchema, run: @escaping @Sendable (JSONValue) async -> String) {
        self.name = name
        self.description = description
        self.parameters = parameters
        self.run = run
    }

    @concurrent func call(arguments: GeneratedContent) async throws -> String {
        await run((try? JSONValue.parse(arguments.jsonString)) ?? .null)
    }
}

private actor ToolCallRecorder {
    var calls: [AIToolCall] = []
    func append(_ call: AIToolCall) { calls.append(call) }
}

/// JSON Schema (the instruction sets' subset) to a guided-generation schema. Properties keep
/// their order, which is the order the model generates them in.
@available(iOS 27.0, macOS 27.0, visionOS 27.0, *)
enum GuidedSchema {
    static func dynamic(_ schema: JSONValue, name: String) -> DynamicGenerationSchema {
        let description = schema["description"]?.stringValue
        if let options = schema["enum"]?.arrayValue?.compactMap(\.stringValue), !options.isEmpty {
            return DynamicGenerationSchema(name: name, description: description, anyOf: options)
        }
        if let choices = schema["anyOf"]?.arrayValue, !choices.isEmpty {
            return DynamicGenerationSchema(name: name, description: description,
                                           anyOf: choices.enumerated().map { dynamic($1, name: "\(name)_\($0)") })
        }
        switch schema["type"]?.stringValue {
        case "object":
            let required = Set(schema["required"]?.arrayValue?.compactMap(\.stringValue) ?? [])
            let properties = (schema["properties"]?.objectValue ?? JSONObject()).map { key, child in
                DynamicGenerationSchema.Property(name: key, description: child["description"]?.stringValue,
                                                 schema: dynamic(child, name: "\(name)_\(key)"), isOptional: !required.contains(key))
            }
            return DynamicGenerationSchema(name: name, description: description, properties: properties)
        case "array":
            return DynamicGenerationSchema(arrayOf: dynamic(schema["items"] ?? .object(["type": .string("string")]), name: "\(name)_item"),
                                           minimumElements: schema["minItems"]?.numberValue.map { Int($0) },
                                           maximumElements: schema["maxItems"]?.numberValue.map { Int($0) })
        case "integer":
            let min = schema["minimum"]?.numberValue.map { Int($0) }, max = schema["maximum"]?.numberValue.map { Int($0) }
            var guides: [GenerationGuide<Int>] = []
            if let min, let max { guides.append(.range(min...max)) } else if let min { guides.append(.minimum(min)) } else if let max { guides.append(.maximum(max)) }
            return DynamicGenerationSchema(type: Int.self, guides: guides)
        case "number":
            let min = schema["minimum"]?.numberValue, max = schema["maximum"]?.numberValue
            var guides: [GenerationGuide<Double>] = []
            if let min, let max { guides.append(.range(min...max)) } else if let min { guides.append(.minimum(min)) } else if let max { guides.append(.maximum(max)) }
            return DynamicGenerationSchema(type: Double.self, guides: guides)
        case "boolean":
            return DynamicGenerationSchema(type: Bool.self)
        default:
            return DynamicGenerationSchema(type: String.self)
        }
    }
}
#endif
