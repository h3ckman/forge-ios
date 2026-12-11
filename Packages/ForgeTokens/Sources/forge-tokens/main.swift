// SPDX-License-Identifier: MPL-2.0
// forge-tokens: writes ForgeTokens' Swift values from forge's design/tokens/*.tokens.json.
//
//   swift run --package-path Packages/ForgeTokens forge-tokens                  write the file
//   swift run --package-path Packages/ForgeTokens forge-tokens --check          fail if it's stale
//   … forge-tokens --tokens <dir>                                              read another folder
//
// By default it reads design/tokens in the forge clone beside forge-ios (found from this
// file's location, also from a worktree), so it runs from any folder. The output records
// the forge commit that last changed the tokens (so it only changes when they do); CI
// checks the file against that commit.
import Foundation
import TokenGeneration

let package = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()  // forge-tokens
    .deletingLastPathComponent()  // Sources
    .deletingLastPathComponent()  // ForgeTokens
let repository = package.deletingLastPathComponent().deletingLastPathComponent()
let output = package.appendingPathComponent("Sources/ForgeTokens/Tokens.generated.swift")

func fail(_ message: String, code: Int32 = 1) -> Never {
    FileHandle.standardError.write(Data("forge-tokens: \(message)\n".utf8))
    exit(code)
}

/// Runs git and returns its trimmed output, or nil if it fails.
func git(_ arguments: [String], in directory: URL) -> String? {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = ["git", "-C", directory.path] + arguments
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    guard (try? process.run()) != nil else { return nil }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { return nil }
    return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
}

var arguments = Array(CommandLine.arguments.dropFirst())
let check = arguments.contains("--check")
arguments.removeAll { $0 == "--check" }
var tokensOverride: URL?
if let index = arguments.firstIndex(of: "--tokens"), index + 1 < arguments.count {
    tokensOverride = URL(fileURLWithPath: arguments[index + 1])
    arguments.removeSubrange(index...index + 1)
}
if !arguments.isEmpty {
    print("usage: forge-tokens [--check] [--tokens <dir>]\nWrites \(output.path) from forge's design/tokens.")
    exit(arguments.contains("--help") || arguments.contains("-h") ? 0 : 2)
}

/// forge beside this checkout; from a worktree, beside the main checkout.
func defaultTokens() -> URL? {
    var roots = [repository]
    if let common = git(["rev-parse", "--path-format=absolute", "--git-common-dir"], in: repository) {
        roots.append(URL(fileURLWithPath: common).deletingLastPathComponent())
    }
    return roots.map { $0.deletingLastPathComponent().appendingPathComponent("forge/design/tokens") }
        .first { FileManager.default.fileExists(atPath: $0.path) }
}

guard let tokens = tokensOverride ?? defaultTokens() else {
    fail("no forge/design/tokens beside this checkout; clone forge beside forge-ios or pass --tokens <dir>")
}

let source: String? = {
    guard let commit = git(["log", "-1", "--format=%H", "--", "."], in: tokens), !commit.isEmpty else { return nil }
    let dirty = git(["status", "--porcelain", "--", "."], in: tokens).map { !$0.isEmpty } ?? false
    return dirty ? "\(commit) plus uncommitted changes (commit them in forge, then regenerate)" : commit
}()

do {
    let generated = try SwiftGenerator.generate(tokensDirectory: tokens, source: source)
    let current = try? String(contentsOf: output, encoding: .utf8)
    if check {
        // CI checks out the commit the file names, so only the values are compared.
        guard SwiftGenerator.withoutSource(generated) == current.map(SwiftGenerator.withoutSource) else {
            fail("Tokens.generated.swift doesn't match \(tokens.path): run `\(SwiftGenerator.command)`.")
        }
        print("Tokens.generated.swift matches \(tokens.path).")
    } else if generated == current {
        print("Tokens.generated.swift is up to date with \(tokens.path).")
    } else {
        try generated.write(to: output, atomically: true, encoding: .utf8)
        print("Wrote \(output.path) from \(tokens.path)\(source.map { " (\($0))" } ?? "").")
    }
} catch {
    fail("\(error)")
}
