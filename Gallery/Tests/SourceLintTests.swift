// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing

/// The baseline's rules as scans of the source in ForgeUI and the Gallery: the old spellings
/// (forge `docs/plans/ui-overhaul/phase-0/conventions.md`, C6) and literal colors and font sizes
/// (`docs/conventions/ui.md` rules 31 and 35), and appearance applied by branching (rule 53).
/// Deliberate exceptions are in `LintAllowlist`.
@Suite("Source lint") struct SourceLintTests {
    @Test func noOldSpellings() throws {
        try check(LintPattern.oldSpellings)
    }

    @Test func noLiterals() throws {
        try check(LintPattern.literals)
    }

    @Test func noAppearanceBranches() throws {
        try check(LintPattern.appearanceBranches)
    }

    private func check(_ patterns: [LintPattern]) throws {
        let files = try SourceFile.kitAndGallery()
        for pattern in patterns {
            let regex = try Regex(pattern.regex)
            var matchedPaths = Set<String>()
            for file in files {
                for (index, line) in file.code.enumerated() where line.contains(regex) {
                    matchedPaths.insert(file.path)
                    guard LintAllowlist.reason(for: file.path, pattern: pattern.id) == nil else { continue }
                    Issue.record("\(file.path):\(index + 1): \(pattern.id) breaks \(pattern.rule). Fix: \(pattern.fix)")
                }
            }
            for exception in LintAllowlist.exceptions where exception.pattern == pattern.id
                && !matchedPaths.contains(exception.path) {
                Issue.record("LintAllowlist: \(exception.path) no longer uses \(pattern.id); remove its entry.")
            }
        }
    }
}

/// One thing the lint looks for, with the rule it breaks and how to fix it.
struct LintPattern {
    let id: String
    let regex: String
    let rule: String
    let fix: String

    static let oldSpellings: [LintPattern] = [
        LintPattern(id: ".foregroundColor(", regex: #"\.foregroundColor\("#, rule: "C6",
                    fix: "`.foregroundStyle(_:)` (docs/conventions/swiftui.md)"),
        LintPattern(id: ".cornerRadius(", regex: #"\.cornerRadius\("#, rule: "C6",
                    fix: "`.clipShape(.rect(cornerRadius:))` (docs/conventions/swiftui.md)"),
        LintPattern(id: "Section(header:", regex: #"Section\(header:"#, rule: "C6",
                    fix: "`Section(\"…\")`, or `Section { } header: { }` (docs/conventions/swiftui.md)"),
        LintPattern(id: ".navigationBarLeading", regex: #"\.navigationBarLeading\b"#, rule: "C6",
                    fix: "`.topBarLeading` (docs/conventions/swiftui.md)"),
        LintPattern(id: ".navigationBarTrailing", regex: #"\.navigationBarTrailing\b"#, rule: "C6",
                    fix: "`.topBarTrailing` (docs/conventions/swiftui.md)"),
        LintPattern(id: ".toolbar(_:for:)", regex: #"\.toolbar\(\.(hidden|visible|automatic), *for:"#, rule: "C6",
                    fix: "`.toolbarVisibility(_:for:)` (docs/conventions/swiftui.md)"),
        LintPattern(id: ".mask(_:)", regex: #"\.mask\((?!alignment:)"#, rule: "C6",
                    fix: "`.mask(alignment:_:)` (docs/conventions/swiftui.md)"),
        LintPattern(id: ".system(_:design:)", regex: #"\.system\(\.[A-Za-z]+, *design: *\.[A-Za-z]+\)"#, rule: "C6",
                    fix: "`.system(_:design:weight:)` (docs/conventions/swiftui.md)"),
        LintPattern(id: "PreviewProvider", regex: #"\bPreviewProvider\b"#, rule: "C6",
                    fix: "`#Preview` (docs/conventions/swiftui.md)"),
        LintPattern(id: "ObservableObject", regex: #"\bObservableObject\b"#, rule: "C6",
                    fix: "`@Observable` (docs/conventions/swiftui.md)"),
    ]

    static let literals: [LintPattern] = [
        LintPattern(id: "color components", regex: #"\b(UI|NS)?Color\((\.[A-Za-z]+, *)?(red|hue|white): *-?\.?[0-9]"#,
                    rule: "rule 31", fix: "a role (`.primary`, `.tint`, a system color) or a ForgeTokens color"),
        LintPattern(id: "hex color", regex: ##"#colorLiteral\(|Color\(hex:|"#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?""##,
                    rule: "rule 31", fix: "a role (`.primary`, `.tint`, a system color) or a ForgeTokens color"),
        LintPattern(id: "fixed font size",
                    regex: #"\.system\(size: *(\.?[0-9]|Tokens\.Spacing)|systemFont\(ofSize: *\.?[0-9]|\.custom\([^)]*size: *\.?[0-9]"#,
                    rule: "rule 35", fix: "a text style (`.body`, `.headline`, `.font(.title)`), which scales with Dynamic Type"),
    ]

    /// A modifier whose body picks between `content` and a changed `content` on a tint or the
    /// color scheme: a branch gives the content a new identity, so switching resets it.
    static let appearanceBranches: [LintPattern] = [
        LintPattern(id: "appearance branch", regex: #"\bif (let (tint|accent)\b|[^{]*\bcolorScheme\b)[^{]*\{ *content\b"#,
                    rule: "rule 53", fix: "set the value unconditionally (`.tint(tint)` takes an optional), or `.appAppearance(_:)` at the root"),
    ]
}

/// A Swift file under ForgeUI's or the Gallery's sources, with its comments blanked out.
struct SourceFile {
    /// The path from the repository's root.
    let path: String
    /// One entry per line, comments removed, so line numbers match the file.
    let code: [String]

    static let repositoryRoot = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static func kitAndGallery() throws -> [SourceFile] {
        try files(under: "Packages/ForgeUI/Sources") + files(under: "Gallery/Sources")
    }

    static func files(under folder: String) throws -> [SourceFile] {
        let root = repositoryRoot.appending(path: folder)
        let urls = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" } ?? []
        #expect(!urls.isEmpty, "no Swift files under \(root.path)")
        let rootPath = repositoryRoot.standardizedFileURL.path + "/"
        return try urls.map { url in
            let text = try String(contentsOf: url, encoding: .utf8)
            return SourceFile(path: url.standardizedFileURL.path.replacingOccurrences(of: rootPath, with: ""),
                              code: withoutComments(text))
        }.sorted { $0.path < $1.path }
    }

    /// Blanks out `//` and `/* */` comments, leaving string literals, which hold the entries' snippets.
    static func withoutComments(_ text: String) -> [String] {
        let triple = String(repeating: "\"", count: 3)
        var lines: [String] = []
        var blockDepth = 0
        var inMultilineString = false
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let chars = Array(line)
            var kept = ""
            var inString = false
            var i = 0
            func at(_ s: String) -> Bool { chars[i...].starts(with: s) }
            while i < chars.count {
                if blockDepth > 0 {
                    if at("*/") { blockDepth -= 1; i += 2 } else if at("/*") { blockDepth += 1; i += 2 } else { i += 1 }
                } else if inMultilineString {
                    if at(triple) { inMultilineString = false; kept += triple; i += 3 } else { kept.append(chars[i]); i += 1 }
                } else if inString {
                    kept.append(chars[i])
                    if chars[i] == "\\", i + 1 < chars.count { kept.append(chars[i + 1]); i += 1 } else if chars[i] == "\"" { inString = false }
                    i += 1
                } else if at("//") {
                    break
                } else if at("/*") {
                    blockDepth = 1; i += 2
                } else if at(triple) {
                    inMultilineString = true; kept += triple; i += 3
                } else {
                    if chars[i] == "\"" { inString = true }
                    kept.append(chars[i]); i += 1
                }
            }
            lines.append(kept)
        }
        return lines
    }
}
