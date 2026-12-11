// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A GBNF grammar (llama.cpp's grammar format) that accepts exactly the JSON documents of an
/// instruction set's schema subset, so a local model's sampler can only produce text that
/// parses and has the document's shape (forge D-51: guided generation for small models).
///
/// Written here, in the portable package, so the iOS and Android apps constrain the same
/// model file with the same grammar. Properties come out in schema order, which is the order
/// the model generates them: the choice before the values that depend on it. What a grammar
/// can't express (numeric ranges, string lengths beyond `maxLength`) is still checked by
/// `JSONSchema.validate` afterwards.
public struct GBNF: Sendable, Hashable, CustomStringConvertible {
    public private(set) var rules: [(name: String, body: String)] = []
    public let root: String

    public var description: String { text }

    /// The grammar as llama.cpp reads it.
    public var text: String { rules.map { "\($0.name) ::= \($0.body)" }.joined(separator: "\n") + "\n" }

    public static func == (lhs: GBNF, rhs: GBNF) -> Bool { lhs.text == rhs.text && lhs.root == rhs.root }
    public func hash(into hasher: inout Hasher) { hasher.combine(text) }

    /// A grammar whose `root` accepts one JSON document fitting `schema`.
    public init(schema: JSONValue) {
        var builder = Builder()
        let body = builder.value(schema, name: "root")
        builder.define("root", body)
        rules = builder.finished()
        root = "root"
    }

    /// A grammar whose `root` is one of `alternatives`, each a JSON document of its schema.
    public init(anyOf alternatives: [(name: String, schema: JSONValue)]) {
        var builder = Builder()
        var names: [String] = []
        for alternative in alternatives {
            let name = builder.unique(alternative.name)
            let body = builder.value(alternative.schema, name: name)
            names.append(builder.define(name, body))
        }
        builder.define("root", names.joined(separator: " | "))
        rules = builder.finished()
        root = "root"
    }

    /// A GBNF string literal: `"…"` with quotes, backslashes and control characters escaped.
    public static func literal(_ text: String) -> String {
        var out = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            default:
                if scalar.value < 0x20 { out += String(format: "\\x%02X", scalar.value) } else { out.unicodeScalars.append(scalar) }
            }
        }
        return out + "\""
    }

    /// The JSON text of `value` as a GBNF literal: how an enum option or a constant appears.
    static func jsonLiteral(_ value: JSONValue) -> String { literal(value.text()) }

    private struct Builder {
        var order: [String] = []
        var bodies: [String: String] = [:]
        var shared: Set<String> = []

        mutating func finished() -> [(name: String, body: String)] {
            use("ws")
            // `root` first, then the rest in definition order, then the shared primitives.
            let named = (["root"] + order.filter { $0 != "root" }).compactMap { name in bodies[name].map { (name, $0) } }
            return named + Self.primitives.filter { shared.contains($0.name) }
        }

        func unique(_ wanted: String) -> String {
            let base = Self.sanitize(wanted)
            var name = base, n = 1
            while bodies[name] != nil || Self.primitives.contains(where: { $0.name == name }) { n += 1; name = "\(base)-\(n)" }
            return name
        }

        @discardableResult
        mutating func define(_ name: String, _ body: String) -> String {
            if bodies[name] == nil { order.append(name) }
            bodies[name] = body
            return name
        }

        @discardableResult
        mutating func use(_ primitive: String) -> String {
            guard shared.insert(primitive).inserted else { return primitive }
            for dependency in Self.dependencies[primitive, default: []] { use(dependency) }
            return primitive
        }

        static let dependencies: [String: [String]] = [
            "value": ["object-any", "array-any", "string", "number", "boolean", "ws"],
            "object-any": ["string", "value", "ws"],
            "array-any": ["value", "ws"],
            "string": ["char"],
            "integer": ["natural"],
            "unsigned-number": ["natural"],
            "number": ["unsigned-number"],
        ]

        /// The body of a rule for `schema`; nested objects and arrays get rules of their own.
        mutating func value(_ schema: JSONValue, name: String) -> String {
            if let constant = schema["const"] { return GBNF.jsonLiteral(constant) }
            if let options = schema["enum"]?.arrayValue, !options.isEmpty {
                return options.map(GBNF.jsonLiteral).joined(separator: " | ")
            }
            if let choices = schema["anyOf"]?.arrayValue, !choices.isEmpty {
                return choices.enumerated().map { i, choice in
                    define(unique("\(name)-\(i)"), value(choice, name: "\(name)-\(i)"))
                }.joined(separator: " | ")
            }
            let types = schema["type"]?.arrayValue?.compactMap(\.stringValue) ?? [schema["type"]?.stringValue].compactMap { $0 }
            if types.count > 1 {
                return types.map { type in
                    var single = schema.objectValue ?? JSONObject()
                    single["type"] = .string(type)
                    let rule = unique("\(name)-\(type)")
                    return define(rule, value(.object(single), name: rule))
                }.joined(separator: " | ")
            }
            switch types.first {
            case "object": return object(schema, name: name)
            case "array": return array(schema, name: name)
            case "string":
                if let max = schema["maxLength"]?.numberValue.map({ Int($0) }) {
                    let min = schema["minLength"]?.numberValue.map { Int($0) } ?? 0
                    use("char")
                    return "\"\\\"\" char{\(min),\(max)} \"\\\"\""
                }
                return use("string")
            case "integer":
                return (schema["minimum"]?.numberValue ?? -1) >= 0 ? use("natural") : use("integer")
            case "number":
                return (schema["minimum"]?.numberValue ?? -1) >= 0 ? use("unsigned-number") : use("number")
            case "boolean": return use("boolean")
            case "null": return "\"null\""
            default: return use("value")
            }
        }

        private mutating func object(_ schema: JSONValue, name: String) -> String {
            let properties = schema["properties"]?.objectValue ?? JSONObject()
            let required = Set(schema["required"]?.arrayValue?.compactMap(\.stringValue) ?? [])
            guard !properties.isEmpty else { return "\"{\" ws \"}\"" }

            var members: [(text: String, required: Bool)] = []
            for (key, child) in properties {
                let childName = unique("\(name)-\(key)")
                let body = value(child, name: childName)
                let ref = Self.isSimple(body) ? body : define(childName, body)
                members.append(("\(GBNF.literal("\"" + key + "\"")) ws \":\" ws \(ref)", required.contains(key)))
            }

            let inner: String
            if let first = members.firstIndex(where: \.required) {
                // Optional members before the first required one carry a trailing comma,
                // the ones after it a leading comma, so every choice is valid JSON.
                let before = members[..<first].map { "(\($0.text) \",\" ws)?" }
                let after = members[(first + 1)...].map { $0.required ? "\",\" ws \($0.text)" : "(\",\" ws \($0.text))?" }
                inner = (before + [members[first].text] + after).joined(separator: " ")
            } else {
                // All optional: any subset, in order. Each alternative starts at a different member.
                let alternatives = members.indices.map { start in
                    ([members[start].text] + members[(start + 1)...].map { "(\",\" ws \($0.text))?" }).joined(separator: " ")
                }
                inner = "(" + alternatives.map { "(\($0))" }.joined(separator: " | ") + ")?"
            }
            return "\"{\" ws \(inner) ws \"}\""
        }

        private mutating func array(_ schema: JSONValue, name: String) -> String {
            // `prefixItems`: exactly these items, in this order (a narrowed schema's fixed list).
            if let prefix = schema["prefixItems"]?.arrayValue, !prefix.isEmpty {
                let refs = prefix.enumerated().map { i, item in
                    let itemName = unique("\(name)-\(i)")
                    let body = value(item, name: itemName)
                    return Self.isSimple(body) ? body : define(itemName, body)
                }
                return "\"[\" ws " + refs.joined(separator: " \",\" ws ") + " ws \"]\""
            }
            let itemName = unique("\(name)-item")
            let itemBody = value(schema["items"] ?? .object([:]), name: itemName)
            let item = Self.isSimple(itemBody) ? itemBody : define(itemName, itemBody)
            let min = max(0, schema["minItems"]?.numberValue.map { Int($0) } ?? 0)
            let max = schema["maxItems"]?.numberValue.map { Int($0) }
            if let max, max == 0 { return "\"[\" ws \"]\"" }
            let more = max.map { "{\(Swift.max(0, min - 1)),\($0 - 1)}" } ?? (min > 1 ? "{\(min - 1),}" : "*")
            let list = "\(item) (\",\" ws \(item))\(more)"
            return "\"[\" ws " + (min > 0 ? list : "(\(list))?") + " ws \"]\""
        }

        /// A body that can stand in place without a rule of its own: one name or literal.
        static func isSimple(_ body: String) -> Bool {
            !body.contains(" ") || (body.hasPrefix("\"") && body.hasSuffix("\"") && !body.dropFirst().dropLast().contains("\" "))
        }

        static func sanitize(_ name: String) -> String {
            let mapped = name.lowercased().map { $0.isLetter || $0.isNumber ? String($0) : "-" }.joined()
            let collapsed = mapped.split(separator: "-", omittingEmptySubsequences: true).joined(separator: "-")
            return collapsed.isEmpty ? "r" : collapsed
        }

        /// Shared rules, defined once when used. Whitespace and digit runs are bounded so a
        /// small model can't loop on them.
        static let primitives: [(name: String, body: String)] = [
            ("value", "object-any | array-any | string | number | boolean | \"null\""),
            ("object-any", "\"{\" ws (string ws \":\" ws value (\",\" ws string ws \":\" ws value)*)? ws \"}\""),
            ("array-any", "\"[\" ws (value (\",\" ws value)*)? ws \"]\""),
            ("string", "\"\\\"\" char* \"\\\"\""),
            ("char", "[^\"\\\\\\x7F\\x00-\\x1F] | \"\\\\\" ([\"\\\\/bfnrt] | \"u\" [0-9a-fA-F]{4})"),
            ("natural", "\"0\" | [1-9] [0-9]{0,15}"),
            ("integer", "\"-\"? natural"),
            ("unsigned-number", "natural (\".\" [0-9]{1,6})?"),
            ("number", "\"-\"? unsigned-number"),
            ("boolean", "\"true\" | \"false\""),
            ("ws", "[ \\t\\n]{0,4}"),
        ]
    }
}
