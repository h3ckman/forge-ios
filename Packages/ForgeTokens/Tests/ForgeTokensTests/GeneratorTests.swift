// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import TokenGeneration

private let repository = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()

/// forge's design/tokens, when forge is cloned beside this checkout (or FORGE_TOKENS names it).
private let forgeTokens: URL? = {
    let candidates = [ProcessInfo.processInfo.environment["FORGE_TOKENS"].map { URL(fileURLWithPath: $0) },
                      repository.deletingLastPathComponent().appendingPathComponent("forge/design/tokens")]
    return candidates.compactMap { $0 }.first { FileManager.default.fileExists(atPath: $0.path) }
}()

/// Locally, a reminder to regenerate after a token change in forge. CI's own check runs
/// `forge-tokens --check` against the forge commit the file names.
@Test(.enabled(if: forgeTokens != nil, "forge isn't cloned beside forge-ios"))
func generatedFileMatchesForge() throws {
    let generated = try SwiftGenerator.generate(tokensDirectory: try #require(forgeTokens))
    let committed = try String(contentsOf: repository.appendingPathComponent(
        "Packages/ForgeTokens/Sources/ForgeTokens/Tokens.generated.swift"), encoding: .utf8)
    #expect(SwiftGenerator.withoutSource(generated) == SwiftGenerator.withoutSource(committed),
            "Tokens.generated.swift doesn't match forge: run `\(SwiftGenerator.command)`")
}

@Test func theSourceLineIsIgnoredWhenComparing() throws {
    let files: [(name: String, data: Data)] = [("a.tokens.json", Data(#"{"a": {"$type": "number", "b": {"$value": 1}}}"#.utf8))]
    let plain = try SwiftGenerator.generate(files: files)
    let sourced = try SwiftGenerator.generate(TokenSet(files: files), source: "0123abcd")
    #expect(sourced.contains(SwiftGenerator.sourcePrefix + "0123abcd\n"))
    #expect(SwiftGenerator.withoutSource(sourced) == SwiftGenerator.withoutSource(plain))
}

private func generate(_ json: String) throws -> String {
    try SwiftGenerator.generate(files: [("test.tokens.json", Data(json.utf8))])
}

private func error(_ json: String) -> String? {
    do { _ = try generate(json); return nil } catch { return "\(error)" }
}

private let red = ##"{"colorSpace": "srgb", "components": [1, 0, 0], "hex": "#ff0000"}"##

@Test func inheritsTypeAndResolvesReferences() throws {
    let swift = try generate("""
    {"$description": "license line", "space": {"$type": "dimension",
      "s": {"$value": {"value": 8, "unit": "px"}, "$description": "Small."},
      "card": {"$value": "{space.s}"}}}
    """)
    #expect(swift.contains("public enum Space {"))
    #expect(swift.contains("    /// Small.\n        public static let s: Double = 8\n"))
    #expect(swift.contains("public static let card: Double = 8"))
}

@Test func referencesCarryModes() throws {
    let swift = try generate("""
    {"color": {"$type": "color",
      "base": {"$value": \(red), "$extensions": {"forge.modes": {"dark": \(red), "lightIncreasedContrast": \(red), "darkIncreasedContrast": \(red)}}},
      "alias": {"$value": "{color.base}"}}}
    """)
    #expect(swift.contains("public static let alias: AdaptiveColor = AdaptiveColor("))
}

@Test func durationsInSecondsAndCollections() throws {
    let swift = try generate("""
    {"motion": {"$type": "duration", "$extensions": {"forge.swift": {"collection": "array"}},
      "step10": {"$value": {"value": 2, "unit": "s"}}, "step2": {"$value": {"value": 150, "unit": "ms"}}}}
    """)
    #expect(swift.contains("public static let step2: Double = 0.15"))
    #expect(swift.contains("public static let all: [Double] = [step2, step10]"))
}

@Test(arguments: [
    (#"{"a": {"b": {"$value": 1}}}"#, "no $type"),
    (#"{"a": {"$type": "dimension", "b": {"$value": "{a.c}"}}}"#, "doesn't exist"),
    (#"{"a": {"$type": "dimension", "b": {"$value": "{a.c}"}, "c": {"$value": "{a.b}"}}}"#, "refers to itself"),
    (#"{"a": {"$type": "dimension", "b": {"$value": {"value": 1, "unit": "rem"}}}}"#, "px"),
    (##"{"a": {"$type": "color", "b": {"$value": {"colorSpace": "srgb", "components": [1, 0, 0], "hex": "#00ff00"}}}}"##, "doesn't match"),
    (##"{"a": {"$type": "color", "b": {"$value": {"colorSpace": "srgb", "components": [0, 0, 0], "alpha": 0.3, "hex": "#000000cc"}}}}"##, "doesn't match"),
    (#"{"a": {"$type": "color", "b": {"$value": {"colorSpace": "display-p3", "components": [1, 0, 0]}}}}"#, "srgb"),
    (#"{"a": {"$type": "color", "b": {"$value": {"colorSpace": "srgb", "components": [1, 0, 0]}, "$extensions": {"forge.modes": {"dark": {"colorSpace": "srgb", "components": [0, 0, 0]}}}}}}"#, "no lightIncreasedContrast"),
    (#"{"a": {"$type": "shadow", "b": {"$value": {}}}}"#, "isn't supported"),
    (#"{"a": {"$type": "number", "Bad-Name": {"$value": 1}}}"#, "lowerCamelCase"),
    (#"{"a": {"$type": "number", "b": {"$value": 1, "$bogus": 2}}}"#, "can't hold"),
])
func rejects(json: String, message: String) {
    let failure = error(json)
    #expect(failure?.contains(message) == true, "got \(failure ?? "no error")")
}

/// DTCG's six-digit `hex` is the fallback without alpha, so it matches a translucent color.
@Test func acceptsASixDigitHexWithAlpha() {
    #expect(error(##"{"a": {"$type": "color", "b": {"$value": {"colorSpace": "srgb", "components": [0, 0, 0], "alpha": 0.3, "hex": "#000000"}}}}"##) == nil)
}

@Test func rejectsTheSameGroupInTwoFiles() {
    let file = Data(#"{"a": {"$type": "number", "b": {"$value": 1}}}"#.utf8)
    #expect(throws: TokenError.self) { try SwiftGenerator.generate(files: [("one", file), ("two", file)]) }
}

@Test func namesSortWithNumbersAsNumbers() {
    #expect(SwiftGenerator.sortedNames(["tool10", "tool2", "b", "a", "tool1"]) == ["a", "b", "tool1", "tool2", "tool10"])
}
