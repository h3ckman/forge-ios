// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Writes a color token as an asset catalog color set (`Contents.json` of a `.colorset`), so the
/// app's AccentColor is forge's `color.accent` in every appearance: the tint iOS gives every
/// control, with switches left in iOS's green as an asset accent color leaves them.
public enum ColorSetGenerator {
    /// The color set for the token at `path` (dotted, such as `color.accent`) in a folder of
    /// `*.tokens.json` files.
    public static func colorSet(_ path: String, tokensDirectory: URL) throws -> String {
        try colorSet(path, in: TokenSet(directory: tokensDirectory))
    }

    /// The same, for token files given as data, for tests.
    public static func colorSet(_ path: String, files: [(name: String, data: Data)]) throws -> String {
        try colorSet(path, in: TokenSet(files: files))
    }

    static func colorSet(_ dotted: String, in set: TokenSet) throws -> String {
        let path = dotted.split(separator: ".").map(String.init)
        guard let found = set.token(at: path) else { throw TokenError(path, "doesn't exist") }
        let token = try set.resolved(found)
        guard token.type == "color" else { throw TokenError(path, "is a \(token.type ?? "token"), not a color") }
        let modes = token.extensions["forge.modes"]?.object ?? [:]
        // Light, dark, and each with increased contrast, as asset catalogs name them.
        let appearances: [(value: JSONValue?, dark: Bool, contrast: Bool)] = [
            (token.value, false, false), (modes["dark"], true, false),
            (modes["lightIncreasedContrast"], false, true), (modes["darkIncreasedContrast"], true, true),
        ]
        var entries: [String] = []
        for appearance in appearances {
            guard let value = appearance.value else { continue }
            guard let object = value.object, let c = object["components"]?.array?.compactMap(\.number), c.count == 3 else {
                throw TokenError(path, "a color set needs sRGB components")
            }
            let alpha = object["alpha"]?.number ?? 1
            var tags: [String] = []
            if appearance.dark { tags.append(#"{ "appearance" : "luminosity", "value" : "dark" }"#) }
            if appearance.contrast { tags.append(#"{ "appearance" : "contrast", "value" : "high" }"#) }
            let components = [("red", c[0]), ("green", c[1]), ("blue", c[2]), ("alpha", alpha)]
                .map { "          \"\($0.0)\" : \"\(String(format: "%.4f", $0.1))\"" }.joined(separator: ",\n")
            var entry = "    {\n"
            if !tags.isEmpty { entry += "      \"appearances\" : [ \(tags.joined(separator: ", ")) ],\n" }
            entry += "      \"color\" : {\n        \"color-space\" : \"srgb\",\n        \"components\" : {\n\(components)\n        }\n      },\n"
            entry += "      \"idiom\" : \"universal\"\n    }"
            entries.append(entry)
        }
        return "{\n  \"colors\" : [\n\(entries.joined(separator: ",\n"))\n  ],\n  \"info\" : {\n    \"author\" : \"forge-tokens\",\n    \"version\" : 1\n  }\n}\n"
    }
}
