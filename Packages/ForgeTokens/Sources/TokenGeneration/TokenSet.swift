// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A problem in the token files, with the token's path.
public struct TokenError: Error, CustomStringConvertible, Equatable {
    public let description: String
    init(_ path: [String], _ message: String) {
        description = path.isEmpty ? message : "\(path.joined(separator: ".")): \(message)"
    }
}

/// One design token: a `$value` with its type, after `$type` inheritance.
struct Token {
    var path: [String]
    var type: String?
    var value: JSONValue
    var description: String?
    var extensions: [String: JSONValue]

    var name: String { path.last ?? "" }
    var aliasTarget: [String]? {
        guard let text = value.string, text.hasPrefix("{"), text.hasSuffix("}") else { return nil }
        return text.dropFirst().dropLast().split(separator: ".").map(String.init)
    }
}

/// A group of tokens and groups.
struct Group {
    var path: [String]
    var description: String?
    var extensions: [String: JSONValue]
    var tokens: [String: Token] = [:]
    var groups: [String: Group] = [:]

    var name: String { path.last ?? "" }
}

/// Every token in a folder of `*.tokens.json` files, in the Design Tokens Community Group
/// format (2025.10): groups nest, `$type` is inherited, and `{group.token}` refers to
/// another token. Each file's own `$description` (its license line) is not a token.
struct TokenSet {
    var root = Group(path: [], description: nil, extensions: [:])

    init(directory: URL) throws {
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
            .filter { $0.hasSuffix(".tokens.json") }
            .sorted()
        guard !names.isEmpty else { throw TokenError([], "no *.tokens.json files in \(directory.path)") }
        try self.init(files: names.map { ($0, try Data(contentsOf: directory.appendingPathComponent($0))) })
    }

    init(files: [(name: String, data: Data)]) throws {
        for file in files {
            let json: JSONValue
            do { json = try JSONDecoder().decode(JSONValue.self, from: file.data) } catch {
                throw TokenError([], "\(file.name) isn't valid JSON: \(error)")
            }
            guard let object = json.object else { throw TokenError([], "\(file.name) must hold a JSON object") }
            for (key, value) in object where !key.hasPrefix("$") {
                if root.tokens[key] != nil || root.groups[key] != nil {
                    throw TokenError([key], "defined in more than one file (again in \(file.name))")
                }
                try Self.add(key, value, to: &root, inheritedType: nil)
            }
        }
    }

    private static let groupKeys: Set<String> = ["$type", "$description", "$extensions", "$deprecated"]
    private static let tokenKeys: Set<String> = ["$value", "$type", "$description", "$extensions", "$deprecated"]

    private static func add(_ name: String, _ json: JSONValue, to parent: inout Group, inheritedType: String?) throws {
        let path = parent.path + [name]
        guard name.first?.isLetter == true, name.first?.isLowercase == true,
              name.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else {
            throw TokenError(path, "names are lowerCamelCase letters and digits")
        }
        guard let object = json.object else { throw TokenError(path, "must be a group or a token (an object)") }
        let type = object["$type"]?.string ?? inheritedType
        let extensions = object["$extensions"]?.object ?? [:]
        let description = object["$description"]?.string

        if let value = object["$value"] {
            if let key = object.keys.first(where: { !tokenKeys.contains($0) }) {
                throw TokenError(path, "a token can't hold \(key)")
            }
            parent.tokens[name] = Token(path: path, type: type, value: value, description: description, extensions: extensions)
        } else {
            if let key = object.keys.first(where: { $0.hasPrefix("$") && !groupKeys.contains($0) }) {
                throw TokenError(path, "unknown group property \(key)")
            }
            var group = Group(path: path, description: description, extensions: extensions)
            for (key, child) in object where !key.hasPrefix("$") {
                try add(key, child, to: &group, inheritedType: type)
            }
            parent.groups[name] = group
        }
    }

    /// The token at a path.
    func token(at path: [String]) -> Token? {
        var group = root
        for name in path.dropLast() {
            guard let next = group.groups[name] else { return nil }
            group = next
        }
        return path.last.flatMap { group.tokens[$0] }
    }

    /// The token with references followed: the target's type, value, and extensions, under
    /// the token's own path and description.
    func resolved(_ token: Token, seen: [[String]] = []) throws -> Token {
        guard let target = token.aliasTarget else {
            guard token.type != nil else { throw TokenError(token.path, "no $type here or on a group above") }
            return token
        }
        if seen.contains(target) || target == token.path { throw TokenError(token.path, "refers to itself") }
        guard let next = self.token(at: target) else {
            throw TokenError(token.path, "refers to {\(target.joined(separator: "."))}, which doesn't exist")
        }
        let end = try resolved(next, seen: seen + [token.path])
        if let type = token.type, type != end.type {
            throw TokenError(token.path, "is a \(type) but refers to a \(end.type ?? "token without a type")")
        }
        return Token(path: token.path, type: end.type, value: end.value,
                     description: token.description ?? end.description, extensions: end.extensions)
    }
}
