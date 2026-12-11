// SPDX-License-Identifier: MPL-2.0
// forge-tokens: writes ForgeTokens' Swift values from design/tokens/*.tokens.json.
//
//   swift run --package-path Packages/ForgeTokens forge-tokens          write the file
//   swift run --package-path Packages/ForgeTokens forge-tokens --check  fail if it's stale
//
// Paths are found from this file's location, so it runs from any folder.
import Foundation
import TokenGeneration

let repository = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()  // forge-tokens
    .deletingLastPathComponent()  // Sources
    .deletingLastPathComponent()  // ForgeTokens
    .deletingLastPathComponent()  // Packages
    .deletingLastPathComponent()
let tokens = repository.appendingPathComponent("design/tokens")
let output = repository.appendingPathComponent("Packages/ForgeTokens/Sources/ForgeTokens/Tokens.generated.swift")
let arguments = Set(CommandLine.arguments.dropFirst())

if arguments.contains("--help") || arguments.contains("-h") || !arguments.isSubset(of: ["--check"]) {
    print("usage: forge-tokens [--check]\nWrites \(output.path) from \(tokens.path)/*.tokens.json; --check only compares.")
    exit(arguments.contains("--help") || arguments.contains("-h") ? 0 : 2)
}

do {
    let generated = try SwiftGenerator.generate(tokensDirectory: tokens)
    let current = try? String(contentsOf: output, encoding: .utf8)
    if generated == current {
        print("Tokens.generated.swift is up to date.")
    } else if arguments.contains("--check") {
        FileHandle.standardError.write(Data("Tokens.generated.swift is out of date: run `\(SwiftGenerator.command)`.\n".utf8))
        exit(1)
    } else {
        try generated.write(to: output, atomically: true, encoding: .utf8)
        print("Wrote \(output.path).")
    }
} catch {
    FileHandle.standardError.write(Data("forge-tokens: \(error)\n".utf8))
    exit(1)
}
