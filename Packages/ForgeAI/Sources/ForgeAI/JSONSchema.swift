// SPDX-License-Identifier: MPL-2.0
import Foundation

/// The JSON Schema subset instruction sets use (forge `ai/spec/instruction-set.schema.json`):
/// type, properties, required, additionalProperties, items, enum, const, anyOf, minimum,
/// maximum, minItems, maxItems, minLength, maxLength. Every provider's output is checked
/// against the full schema here, whatever the provider could enforce itself.
public enum JSONSchema {
    /// Problems with `value`, each with its JSON path; empty when it conforms.
    public static func validate(_ value: JSONValue, against schema: JSONValue, path: String = "$") -> [String] {
        guard case .object(let s) = schema else { return [] }
        var problems: [String] = []

        if let constant = s["const"], constant != value {
            problems.append("\(path): must be \(constant.text())")
        }
        if let options = s["enum"]?.arrayValue, !options.contains(value) {
            problems.append("\(path): \(value.text()) is not one of \(options.map { $0.text() }.joined(separator: ", "))")
        }
        if let choices = s["anyOf"]?.arrayValue,
           !choices.contains(where: { validate(value, against: $0, path: path).isEmpty }) {
            problems.append("\(path): matches none of the allowed shapes")
        }
        if let type = s["type"] {
            let types = type.arrayValue?.compactMap(\.stringValue) ?? [type.stringValue].compactMap { $0 }
            if !types.isEmpty, !types.contains(where: { matches(value, type: $0) }) {
                problems.append("\(path): expected \(types.joined(separator: " or ")), got \(kind(of: value))")
                return problems
            }
        }

        switch value {
        case .number(let n):
            if let min = s["minimum"]?.numberValue, n < min { problems.append("\(path): \(JSONValue.format(n)) is below \(JSONValue.format(min))") }
            if let max = s["maximum"]?.numberValue, n > max { problems.append("\(path): \(JSONValue.format(n)) is above \(JSONValue.format(max))") }
        case .string(let text):
            if let min = s["minLength"]?.numberValue, Double(text.count) < min { problems.append("\(path): shorter than \(Int(min))") }
            if let max = s["maxLength"]?.numberValue, Double(text.count) > max { problems.append("\(path): longer than \(Int(max))") }
        case .array(let items):
            if let min = s["minItems"]?.numberValue, Double(items.count) < min { problems.append("\(path): fewer than \(Int(min)) items") }
            if let max = s["maxItems"]?.numberValue, Double(items.count) > max { problems.append("\(path): more than \(Int(max)) items") }
            if let itemSchema = s["items"] {
                for (i, item) in items.enumerated() { problems += validate(item, against: itemSchema, path: "\(path)[\(i)]") }
            }
        case .object(let object):
            let properties = s["properties"]?.objectValue ?? JSONObject()
            for name in s["required"]?.arrayValue?.compactMap(\.stringValue) ?? [] where object[name] == nil {
                problems.append("\(path).\(name): missing")
            }
            for (key, child) in object {
                if let propertySchema = properties[key] {
                    problems += validate(child, against: propertySchema, path: "\(path).\(key)")
                } else if s["additionalProperties"] == .bool(false) {
                    problems.append("\(path).\(key): not allowed")
                }
            }
        default: break
        }
        return problems
    }

    static func matches(_ value: JSONValue, type: String) -> Bool {
        switch (type, value) {
        case ("null", .null), ("boolean", .bool), ("number", .number), ("string", .string),
             ("array", .array), ("object", .object): true
        case ("integer", .number(let n)): n == n.rounded()
        default: false
        }
    }

    static func kind(of value: JSONValue) -> String {
        switch value {
        case .null: "null"
        case .bool: "boolean"
        case .number: "number"
        case .string: "string"
        case .array: "array"
        case .object: "object"
        }
    }

    /// The schema as a provider with stricter structured outputs takes it: every object closed
    /// (`additionalProperties: false`), and the numeric, length and item-count limits it can't
    /// enforce moved into the description so the model still reads them. The app checks the
    /// full schema afterwards.
    public static func forStructuredOutputs(_ schema: JSONValue, dropping keywords: Set<String> = ["minimum", "maximum", "minLength", "maxLength", "minItems", "maxItems", "pattern"]) -> JSONValue {
        guard case .object(let s) = schema else { return schema }
        var out = JSONObject()
        var limits: [String] = []
        for (key, value) in s {
            if keywords.contains(key) {
                if let n = value.numberValue { limits.append("\(key) \(JSONValue.format(n))") }
                continue
            }
            switch key {
            case "properties":
                guard case .object(let properties) = value else { out[key] = value; continue }
                out[key] = .object(JSONObject(properties.map { ($0.key, forStructuredOutputs($0.value, dropping: keywords)) }))
            case "items":
                out[key] = forStructuredOutputs(value, dropping: keywords)
            case "anyOf":
                out[key] = .array((value.arrayValue ?? []).map { forStructuredOutputs($0, dropping: keywords) })
            default:
                out[key] = value
            }
        }
        if !limits.isEmpty {
            let note = "(" + limits.joined(separator: ", ") + ")"
            out["description"] = .string([out["description"]?.stringValue, note].compactMap { $0 }.joined(separator: " "))
        }
        if out["type"]?.stringValue == "object", out["additionalProperties"] == nil {
            out["additionalProperties"] = .bool(false)
        }
        return .object(out)
    }
}
