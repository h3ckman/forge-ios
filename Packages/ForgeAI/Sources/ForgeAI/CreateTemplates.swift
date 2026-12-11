// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Create's parametric templates (forge `design/templates/create-templates.json`): names,
/// ranges and defaults that the UI, the AI and the geometry engine share. Geometry is the
/// engine's job; this is what it's given.
public struct TemplateCatalog: Sendable, Hashable {
    public var templates: [CreateTemplate]

    public init(templates: [CreateTemplate]) { self.templates = templates }

    public init(data: Data) throws {
        let json = try JSONValue.parse(data)
        guard json["format"]?.numberValue == 1 else { throw InstructionSetError.unsupportedFormat }
        templates = try (json["templates"]?.arrayValue ?? []).map(CreateTemplate.init(json:))
    }

    public subscript(id: String) -> CreateTemplate? { templates.first { $0.id == id } }

    /// The short list the model chooses from.
    public var summaries: JSONValue {
        .array(templates.map { .object(["id": .string($0.id), "title": .string($0.title), "summary": .string($0.summary)]) })
    }
}

public struct CreateTemplate: Sendable, Hashable, Identifiable {
    public struct Rule: Sendable, Hashable {
        public var less: String
        public var than: String
        public var by: Double
        public var message: String
    }

    public var id: String
    public var title: String
    public var summary: String
    public var keywords: [String]
    public var parameters: [TemplateParameter]
    public var rules: [Rule]
    /// The template's entry as JSON, which `get_template` returns.
    public var json: JSONValue

    init(json: JSONValue) throws {
        guard let id = json["id"]?.stringValue, let title = json["title"]?.stringValue, let summary = json["summary"]?.stringValue else {
            throw InstructionSetError.missing("templates[].id/title/summary")
        }
        self.id = id
        self.title = title
        self.summary = summary
        keywords = json["keywords"]?.arrayValue?.compactMap(\.stringValue) ?? []
        parameters = try (json["parameters"]?.arrayValue ?? []).map(TemplateParameter.init(json:))
        rules = (json["rules"]?.arrayValue ?? []).compactMap { rule in
            guard let less = rule["less"]?.stringValue, let than = rule["than"]?.stringValue else { return nil }
            return Rule(less: less, than: than, by: rule["by"]?.numberValue ?? 0, message: rule["message"]?.stringValue ?? "\(less) must be smaller than \(than)")
        }
        self.json = json
    }

    public func parameter(_ name: String) -> TemplateParameter? { parameters.first { $0.name == name } }
}

public enum ParameterValue: Sendable, Hashable {
    case number(Double)
    case option(String)
    case flag(Bool)

    public var number: Double? { if case .number(let n) = self { n } else { nil } }
}

public struct TemplateParameter: Sendable, Hashable, Identifiable {
    public enum Kind: String, Sendable { case number, integer, choice, boolean }

    public var name: String
    public var kind: Kind
    public var defaultValue: ParameterValue
    public var min: Double?
    public var max: Double?
    public var step: Double?
    public var unit: String?
    public var options: [String]
    public var group: String?
    public var description: String
    public var id: String { name }

    init(json: JSONValue) throws {
        guard let name = json["name"]?.stringValue, let kind = json["type"]?.stringValue.flatMap(Kind.init(rawValue:)),
              let description = json["description"]?.stringValue else {
            throw InstructionSetError.missing("parameters[].name/type/description")
        }
        self.name = name
        self.kind = kind
        self.description = description
        min = json["min"]?.numberValue
        max = json["max"]?.numberValue
        step = json["step"]?.numberValue
        unit = json["unit"]?.stringValue
        options = json["options"]?.arrayValue?.compactMap(\.stringValue) ?? []
        group = json["group"]?.stringValue
        switch (kind, json["default"]) {
        case (.number, .number(let n)?), (.integer, .number(let n)?): defaultValue = .number(n)
        case (.choice, .string(let s)?): defaultValue = .option(s)
        case (.boolean, .bool(let b)?): defaultValue = .flag(b)
        default: throw InstructionSetError.missing("parameters[\(name)].default")
        }
    }
}

// MARK: - The model's proposal, and what the app makes of it

/// `create.fill-template`'s output, decoded. It is a proposal: `FilledTemplate` decides what
/// is used.
public struct TemplateProposal: Sendable, Hashable {
    public enum Basis: String, Sendable, Hashable { case measured, described, photo, inferred, `default` }

    public struct Parameter: Sendable, Hashable {
        public var name: String
        public var value: ParameterValue?
        public var basis: Basis
        public var note: String?
    }

    public var templateID: String
    public var fit: String
    public var parameters: [Parameter]
    public var questions: [String]
    public var summary: String

    public init(json: JSONValue) {
        templateID = json["templateId"]?.stringValue ?? "none"
        fit = json["fit"]?.stringValue ?? "none"
        parameters = (json["parameters"]?.arrayValue ?? []).compactMap { p in
            guard let name = p["name"]?.stringValue else { return nil }
            let value: ParameterValue? = p["number"]?.numberValue.map(ParameterValue.number)
                ?? p["option"]?.stringValue.map(ParameterValue.option)
                ?? p["flag"]?.boolValue.map(ParameterValue.flag)
            return Parameter(name: name, value: value, basis: p["basis"]?.stringValue.flatMap(Basis.init(rawValue:)) ?? .inferred,
                             note: p["note"]?.stringValue)
        }
        questions = json["questions"]?.arrayValue?.compactMap(\.stringValue) ?? []
        summary = json["summary"]?.stringValue ?? ""
    }

    public func parameter(_ name: String) -> Parameter? { parameters.first { $0.name == name } }
}

/// A template with every parameter set: the proposal's values where they're usable, the
/// defaults elsewhere. Values are clamped to their ranges, measurements are never altered,
/// and a value claimed as measured that matches no measurement is relabelled as AI's. This,
/// not the model, decides what reaches the geometry engine.
public struct FilledTemplate: Sendable, Hashable {
    public enum Origin: String, Sendable, Hashable {
        case measured, described, photo, ai, `default`

        /// Whether AI chose the value (it gets the AI mark, forge D-45).
        public var isAI: Bool { self == .described || self == .photo || self == .ai }
    }

    public struct Value: Sendable, Hashable, Identifiable {
        public var parameter: TemplateParameter
        public var value: ParameterValue
        public var origin: Origin
        public var note: String?
        public var id: String { parameter.name }
    }

    public var template: CreateTemplate
    public var values: [Value]
    /// What the app changed or ignored in the proposal, for the person and the evals.
    public var adjustments: [String]
    /// Rules the values break; the part can't be built until they're fixed.
    public var problems: [String]

    public subscript(name: String) -> Value? { values.first { $0.parameter.name == name } }

    public init(template: CreateTemplate, proposal: TemplateProposal?, measurementsMM: [Double] = []) {
        self.template = template
        var adjustments: [String] = []
        for p in proposal?.parameters ?? [] where template.parameter(p.name) == nil {
            adjustments.append("Ignored \(p.name): not a parameter of \(template.id)")
        }
        values = template.parameters.map { parameter in
            guard let proposed = proposal?.parameter(parameter.name), let raw = proposed.value, proposed.basis != .default else {
                return Value(parameter: parameter, value: parameter.defaultValue, origin: .default)
            }
            var origin: Origin = switch proposed.basis {
            case .measured: .measured
            case .described: .described
            case .photo: .photo
            case .inferred, .default: .ai
            }
            switch (parameter.kind, raw) {
            case (.number, .number(var n)), (.integer, .number(var n)):
                if origin == .measured, !measurementsMM.contains(where: { abs($0 - n) < 0.001 }) {
                    adjustments.append("\(parameter.name): \(JSONValue.format(n)) matches no measurement; marked as AI's")
                    origin = .ai
                }
                if parameter.kind == .integer, n != n.rounded() {
                    n = n.rounded()
                    adjustments.append("\(parameter.name): rounded to \(JSONValue.format(n))")
                }
                let clamped = Swift.min(Swift.max(n, parameter.min ?? -.infinity), parameter.max ?? .infinity)
                if clamped != n {
                    adjustments.append("\(parameter.name): \(JSONValue.format(n)) is outside \(JSONValue.format(parameter.min ?? n))–\(JSONValue.format(parameter.max ?? n)); set to \(JSONValue.format(clamped))")
                    if origin == .measured { origin = .ai }
                }
                return Value(parameter: parameter, value: .number(clamped), origin: origin, note: proposed.note)
            case (.choice, .option(let option)) where parameter.options.contains(option):
                return Value(parameter: parameter, value: raw, origin: origin == .measured ? .ai : origin, note: proposed.note)
            case (.boolean, .flag):
                return Value(parameter: parameter, value: raw, origin: origin == .measured ? .ai : origin, note: proposed.note)
            default:
                adjustments.append("\(parameter.name): unusable value; kept the default")
                return Value(parameter: parameter, value: parameter.defaultValue, origin: .default)
            }
        }
        self.adjustments = adjustments
        problems = []
        problems = template.rules.compactMap { rule in
            guard let less = self[rule.less]?.value.number, let than = self[rule.than]?.value.number else { return nil }
            return less + rule.by <= than ? nil : rule.message
        }
    }
}

// MARK: - The create.fill-template feature

/// Everything the app needs to run `create.fill-template`: the input document, the tools,
/// and the checks its output must pass. Providers know nothing of it.
public struct FillTemplateFeature: Sendable {
    public static let id = "create.fill-template"

    public struct Measurement: Sendable, Hashable {
        public var label: String
        public var valueMM: Double
        /// `typed`, `lidar` or `scan`.
        public var source: String
        public var toleranceMM: Double?

        public init(label: String, valueMM: Double, source: String, toleranceMM: Double? = nil) {
            self.label = label
            self.valueMM = valueMM
            self.source = source
            self.toleranceMM = toleranceMM
        }
    }

    public let instructionSet: InstructionSet
    public let catalog: TemplateCatalog

    public init(instructionSet: InstructionSet, catalog: TemplateCatalog) {
        self.instructionSet = instructionSet
        self.catalog = catalog
    }

    /// The feature as shipped with the app.
    public static func bundled() throws -> FillTemplateFeature {
        FillTemplateFeature(instructionSet: try ForgeAIContent.instructionSet(id), catalog: try ForgeAIContent.templates())
    }

    public func input(description: String, measurements: [Measurement], photoFacts: [String] = []) -> JSONValue {
        .object([
            "description": .string(description),
            "measurements": Self.measurementsJSON(measurements),
            "photoFacts": .array(photoFacts.map(JSONValue.string)),
            "templates": catalog.summaries,
        ])
    }

    static func measurementsJSON(_ measurements: [Measurement]) -> JSONValue {
        .array(measurements.map { m in
            var o = JSONObject([("label", .string(m.label)), ("valueMM", .number(m.valueMM)), ("source", .string(m.source))])
            if let t = m.toleranceMM { o["toleranceMM"] = .number(t) }
            return .object(o)
        })
    }

    /// Fills in the parts of an eval case's input that the app supplies (the template list).
    public func completing(_ input: JSONValue) -> JSONValue {
        guard case .object(var o) = input else { return input }
        if o["templates"] == nil { o["templates"] = catalog.summaries }
        return .object(o)
    }

    public var tools: AIToolbox {
        let catalog = catalog
        return AIToolbox([
            "get_template": { input in
                guard let id = input["id"]?.stringValue, let template = catalog[id] else {
                    throw ToolError("No template \(input["id"]?.stringValue ?? "?"). Ids: \(catalog.templates.map(\.id).joined(separator: ", "))")
                }
                return template.json
            },
            "to_millimeters": { input in
                guard let value = input["value"]?.numberValue, let unit = input["unit"]?.stringValue else { throw ToolError("value and unit needed") }
                let factor: Double = switch unit {
                case "in": 25.4
                case "ft": 304.8
                case "cm": 10
                default: 1
                }
                return .object(["millimeters": .number((value * factor * 1000).rounded() / 1000)])
            },
        ])
    }

    public func request(_ input: JSONValue, assistance: String = "help") -> AIRequest {
        AIRequest(instructionSet: instructionSet, input: input, assistance: assistance, tools: tools, guidance: guidance)
    }

    /// The prescriptive version for small models (forge D-51): read a template first, choosing
    /// its id from the list, then answer for that template (or none) going through each of its
    /// parameters in order, with the right kind of value inside its range and basis `default`
    /// for the ones the input says nothing about. The app then drops those (the template's
    /// defaults apply) and turns a `fit: none` answer into no template.
    public var guidance: AIGuidance {
        let catalog = catalog, output = instructionSet.output
        return AIGuidance(
            firstTool: "get_template",
            toolInput: { tool, _ in
                guard tool == "get_template" else { return nil }
                return .object([
                    "type": .string("object"),
                    "additionalProperties": .bool(false),
                    "required": .array([.string("id")]),
                    "properties": .object(["id": .object(["type": .string("string"), "enum": .array(catalog.templates.map { .string($0.id) })])]),
                ])
            },
            output: { calls in
                let read = calls.last { $0.name == "get_template" && !$0.isError }
                guard let id = read?.input["id"]?.stringValue, let template = catalog[id] else { return nil }
                return Self.outputSchema(output, for: template)
            },
            finish: Self.finish,
            prepareInput: { input in
                guard case .object(var o) = input, let text = o["description"]?.stringValue else { return input }
                o["description"] = .string(Lengths.annotatingMillimeters(in: text))
                return .object(o)
            }
        )
    }

    @Sendable static func finish(_ answer: JSONValue) -> JSONValue {
        guard case .object(var o) = answer else { return answer }
        if o["fit"]?.stringValue == "none" {
            o["templateId"] = .string("none")
            o["parameters"] = .array([])
        } else if let parameters = o["parameters"]?.arrayValue {
            o["parameters"] = .array(parameters.filter { $0["basis"]?.stringValue != "default" })
        }
        return .object(o)
    }

    /// `output` narrowed to one template: its id or `none`, questions first, then one entry per parameter, in
    /// the template's order (`prefixItems`, which the grammar follows), each naming that
    /// parameter with a value of its kind. `items` says the same for the schema check.
    static func outputSchema(_ output: JSONValue, for template: CreateTemplate) -> JSONValue {
        guard case .object(var schema) = output, case .object(var properties)? = schema["properties"] else { return output }
        let basis = output["properties"]?["parameters"]?["items"]?["properties"]?["basis"] ?? .object(["type": .string("string")])
        if case .object(var id)? = properties["templateId"] {
            id["enum"] = .array([.string(template.id), .string("none")])
            properties["templateId"] = .object(id)
        }
        let entries: [JSONValue] = template.parameters.map { parameter in
            var value = JSONObject()
            let key: String
            switch parameter.kind {
            case .number, .integer:
                key = "number"
                value["type"] = .string(parameter.kind == .integer ? "integer" : "number")
                if let min = parameter.min { value["minimum"] = .number(min) }
                if let max = parameter.max { value["maximum"] = .number(max) }
            case .choice:
                key = "option"
                value["type"] = .string("string")
                value["enum"] = .array(parameter.options.map(JSONValue.string))
            case .boolean:
                key = "flag"
                value["type"] = .string("boolean")
            }
            return .object([
                "type": .string("object"),
                "additionalProperties": .bool(false),
                "required": .array([.string("name"), .string(key), .string("basis")]),
                "properties": .object(JSONObject([
                    ("name", .object(["const": .string(parameter.name)])),
                    (key, .object(value)),
                    ("basis", basis),
                ])),
            ])
        }
        if case .object(var parameters)? = properties["parameters"] {
            parameters["items"] = .object(["anyOf": .array(entries)])
            parameters["prefixItems"] = .array(entries)
            parameters["minItems"] = .number(Double(entries.count))
            parameters["maxItems"] = .number(Double(entries.count))
            properties["parameters"] = .object(parameters)
        }
        // Questions before values: what's unknown is decided before anything is guessed.
        let order = ["templateId", "fit", "questions", "parameters"]
        let ordered = order.compactMap { key in properties[key].map { (key, $0) } } + properties.filter { !order.contains($0.key) }.map { ($0.key, $0.value) }
        schema["properties"] = .object(JSONObject(ordered))
        return .object(schema)
    }

    /// The proposal and the template it fills, as the app will use them; `nil` when no
    /// template fits.
    public func fill(_ output: JSONValue, measurementsMM: [Double]) -> (proposal: TemplateProposal, filled: FilledTemplate?) {
        let proposal = TemplateProposal(json: output)
        return (proposal, catalog[proposal.templateID].map { FilledTemplate(template: $0, proposal: proposal, measurementsMM: measurementsMM) })
    }
}

struct ToolError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}
