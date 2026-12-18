// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing

/// The rules a scan of the source can decide, in ForgeUI and the Gallery: the old spellings
/// (SWIFTUI-17), literal colors and font sizes (UI-31, UI-35), appearance applied by branching
/// and a nil tint below the root (UI-53), prominent buttons without the accent's fill (UI-41),
/// private API (UI-13), the main queue (SWIFT-6), and, in
/// ForgeUI, text that skips its String Catalog (SWIFT-8). Deliberate exceptions are in `LintAllowlist`.
@Suite("Source lint") struct SourceLintTests {
    @Test func noOldSpellings() throws {
        try check(LintPattern.oldSpellings)
    }

    @Test func noLiterals() throws {
        try check(LintPattern.literals)
    }

    /// NavigationLink's overloads that take a destination view are deprecated; the closure forms,
    /// with `destination:` before a `{` or as a trailing closure, are current and never flagged.
    @Test func navigationLinkSpellingFlagsOnlyTheViewOverloads() throws {
        try expectMatches(LintPattern.oldSpellings, "NavigationLink(destination: view)", flagged: [
            "NavigationLink(destination: DetailView(scrum: scrum)) {",
            "NavigationLink(destination: detail, label: { Text(\"Open\") })",
            "NavigationLink(\"Open\", destination: DetailView())",
            "NavigationLink(String(localized: \"Open\"), destination: DetailView())",
        ], passed: [
            "NavigationLink(destination: { DetailView() }, label: { Text(\"Open\") })",
            "NavigationLink(destination: {",
            "NavigationLink(\"Open\", destination: { DetailView() })",
            "NavigationLink(\"Open\") { DetailView() }",
            "NavigationLink { DetailView() } label: {",
            "NavigationLink(value: route) {",
        ])
    }

    @Test func nilTintSamples() throws {
        try expectMatches(LintPattern.nilTint, "nil tint", flagged: [
            ".tint(nil)", ".tint(isOn ? .red : nil)", ".tint(isOn ? nil : .red)", ".tint(isOn ? Color(.red) : nil)",
        ], passed: [
            ".tint(tint)", ".tint(isOn ? .red : .blue)", ".tint(appearance.accent)", ".tint(isOn ? Color(.red) : .blue)",
        ])
    }

    @Test func privateAPISamples() throws {
        try expectMatches(LintPattern.privateAPI, "underscored API", flagged: [
            "            ._colorMatrix(matrix)", "foo()._bar()", "view._overlay(x)", "x = _UIHostingView()",
            "Self._printChanges()",
        ], passed: [
            "self._value = State(initialValue: value)", "_selection = State(initialValue: selection)", "let a = b.c",
        ])
    }

    private func expectMatches(_ patterns: [LintPattern], _ id: String, flagged: [String], passed: [String]) throws {
        let pattern = try #require(patterns.first { $0.id == id })
        let regex = try Regex(pattern.regex)
        for line in flagged { #expect(line.contains(regex), "\(id) should flag: \(line)") }
        for line in passed { #expect(!line.contains(regex), "\(id) should pass: \(line)") }
    }

    /// A prominent button fills with the accent's fill, so its white label keeps its contrast (UI-41):
    /// the kit's short form, `.prominentButton(_:)`. Native entries are exempt when the same control
    /// carries `.tint(.accentFill)` on the same line: they show Apple's spelling on purpose. The lint
    /// reads one line at a time, so a fill on the next line is flagged. Lists of names (a quoted
    /// style) aren't code. The app's own prominent buttons (`App/`) move to the short form in Phase 1.
    @Test func noRawProminentButtons() throws {
        let files = try SourceFile.kitAndGallery()
        try check(LintPattern.rawProminent, in: files)
        try check(LintPattern.nativeProminent, in: files.filter { !$0.path.hasPrefix("Gallery/Sources/Entries/Native/") })
    }

    @Test func rawProminentSamples() throws {
        try expectMatches(LintPattern.rawProminent, "raw prominent button", flagged: [
            "Button(\"Go\") {}.buttonStyle(.borderedProminent)", "    .buttonStyle(.glassProminent)",
            ".buttonStyle(.glassProminent).controlSize(.large)",
        ], passed: [
            ".prominentButton()", ".prominentButton(.glass)", ".buttonStyle(.borderedProminent).tint(.accentFill)",
            ".buttonStyle(.glassProminent).tint(.accentFill)", "builtFrom: [\".buttonStyle(.glassProminent)\", \"Label\"]",
        ])
        try expectMatches(LintPattern.nativeProminent, "prominent button spelled out", flagged: [
            ".buttonStyle(.borderedProminent).tint(.accentFill)",
        ], passed: [".prominentButton()", "builtFrom: [\".buttonStyle(.glassProminent)\", \".tint(.accentFill)\"]"])
    }

    @Test func noAppearanceBranches() throws {
        try check(LintPattern.appearanceBranches)
    }

    @Test func noNilTintBelowTheRoot() throws {
        try check(LintPattern.nilTint)
    }

    @Test func noPrivateAPI() throws {
        try check(LintPattern.privateAPI)
    }

    @Test func noMainQueue() throws {
        try check(LintPattern.mainQueue)
    }

    /// `Text(verbatim:)` with words skips the String Catalog. ForgeUI has its catalog; the Gallery gets
    /// one in forge's 04-words, and previews and sample data are made up, so they're left out.
    @Test func noVerbatimTextInTheKit() throws {
        try check(LintPattern.uncatalogedText,
                  in: SourceFile.files(under: "Packages/ForgeUI/Sources").map(\.outsidePreviews))
    }

    private func check(_ patterns: [LintPattern], in scanned: [SourceFile]? = nil) throws {
        let files = try scanned ?? SourceFile.kitAndGallery()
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
        LintPattern(id: ".foregroundColor(", regex: #"\.foregroundColor\("#, rule: "SWIFTUI-17",
                    fix: "`.foregroundStyle(_:)` (docs/conventions/swiftui.md, SWIFTUI-17)"),
        LintPattern(id: ".cornerRadius(", regex: #"\.cornerRadius\("#, rule: "SWIFTUI-17",
                    fix: "`.clipShape(.rect(cornerRadius:))` (docs/conventions/swiftui.md, SWIFTUI-17)"),
        LintPattern(id: "Section(header:", regex: #"Section\(header:"#, rule: "SWIFTUI-17",
                    fix: "`Section(\"…\")`, or `Section { } header: { }` (docs/conventions/swiftui.md, SWIFTUI-17)"),
        LintPattern(id: ".navigationBarLeading", regex: #"\.navigationBarLeading\b"#, rule: "SWIFTUI-17",
                    fix: "`.topBarLeading` (docs/conventions/swiftui.md, SWIFTUI-17)"),
        LintPattern(id: ".navigationBarTrailing", regex: #"\.navigationBarTrailing\b"#, rule: "SWIFTUI-17",
                    fix: "`.topBarTrailing` (docs/conventions/swiftui.md, SWIFTUI-17)"),
        LintPattern(id: ".toolbar(_:for:)", regex: #"\.toolbar\(\.(hidden|visible|automatic), *for:"#, rule: "SWIFTUI-17",
                    fix: "`.toolbarVisibility(_:for:)` (docs/conventions/swiftui.md, SWIFTUI-17)"),
        LintPattern(id: ".mask(_:)", regex: #"\.mask\((?!alignment:)"#, rule: "SWIFTUI-17",
                    fix: "`.mask(alignment:_:)` (docs/conventions/swiftui.md, SWIFTUI-17)"),
        LintPattern(id: ".system(_:design:)", regex: #"\.system\(\.[A-Za-z]+, *design: *\.[A-Za-z]+\)"#, rule: "SWIFTUI-17",
                    fix: "`.system(_:design:weight:)` (docs/conventions/swiftui.md, SWIFTUI-17)"),
        LintPattern(id: "PreviewProvider", regex: #"\bPreviewProvider\b"#, rule: "SWIFTUI-17",
                    fix: "`#Preview` (docs/conventions/swiftui.md, SWIFTUI-17)"),
        LintPattern(id: "ObservableObject", regex: #"\bObservableObject\b"#, rule: "SWIFTUI-6",
                    fix: "`@Observable` (docs/conventions/swiftui.md, SWIFTUI-6)"),
        LintPattern(id: "SwitchToggleStyle(tint:)", regex: #"SwitchToggleStyle\( *tint:"#, rule: "SWIFTUI-17",
                    fix: "`.tint(_:)` on the toggle (docs/conventions/swiftui.md, SWIFTUI-17)"),
        LintPattern(id: "NavigationLink(destination: view)", regex: #"NavigationLink\((?:(?:[^()]|\([^()]*\))*[^A-Za-z0-9_])?destination:(?! *\{)"#, rule: "SWIFTUI-17",
                    fix: "`NavigationLink(value:)` with `navigationDestination(for:)` (docs/conventions/swiftui.md, SWIFTUI-41)"),
    ]

    static let literals: [LintPattern] = [
        LintPattern(id: "color components", regex: #"\b(UI|NS)?Color\((\.[A-Za-z]+, *)?(red|hue|white): *-?\.?[0-9]"#,
                    rule: "UI-31", fix: "a role (`.primary`, `.tint`, a system color) or a ForgeTokens color"),
        LintPattern(id: "hex color", regex: ##"#colorLiteral\(|Color\(hex:|"#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?""##,
                    rule: "UI-31", fix: "a role (`.primary`, `.tint`, a system color) or a ForgeTokens color"),
        LintPattern(id: "fixed font size",
                    regex: #"\.system\(size: *(\.?[0-9]|Tokens\.Spacing)|systemFont\(ofSize: *\.?[0-9]|\.custom\([^)]*size: *\.?[0-9]"#,
                    rule: "UI-35", fix: "a text style (`.body`, `.headline`, `.font(.title)`), which scales with Dynamic Type"),
    ]

    /// A modifier whose body picks between `content` and a changed `content` on a tint or the
    /// color scheme: a branch gives the content a new identity, so switching resets it.
    static let appearanceBranches: [LintPattern] = [
        LintPattern(id: "appearance branch", regex: #"\bif (let (tint|accent)\b|[^{]*\bcolorScheme\b)[^{]*\{ *content\b"#,
                    rule: "UI-53", fix: "set the value unconditionally (`.tint(tint)` takes an optional), or `.appAppearance(_:)` at the root"),
    ]

    /// iOS's prominent styles without the accent's fill: white on the accent fails contrast in Dark
    /// and with Increase Contrast (forge `color.accentFill`).
    static let rawProminent: [LintPattern] = [
        LintPattern(id: "raw prominent button", regex: #"(^|[^"])\.buttonStyle\(\.(bordered|glass)Prominent\)(?!\.tint\(\.accentFill\))"#,
                    rule: "UI-41", fix: "`.prominentButton()` or `.prominentButton(.glass)` (ForgeUI's `AccentFill.swift`); a native entry adds `.tint(.accentFill)` on the same line"),
    ]

    /// Apple's spelling with the fill, which only native entries show; kit and pattern code uses the short form.
    static let nativeProminent: [LintPattern] = [
        LintPattern(id: "prominent button spelled out", regex: #"(^|[^"])\.buttonStyle\(\.(bordered|glass)Prominent\)\.tint\(\.accentFill\)"#,
                    rule: "UI-41", fix: "`.prominentButton()` or `.prominentButton(.glass)`; only native entries spell out Apple's style"),
    ]

    /// A nil tint below the root clears every tint above it, a conditional one included: `nil`
    /// on either side of a `?:`, with one level of parentheses inside the call.
    static let nilTint: [LintPattern] = [
        LintPattern(id: "nil tint", regex: #"\.tint\( *nil *\)|\.tint\((?:[^()]|\([^()]*\))*\?(?:[^()]|\([^()]*\))*[^A-Za-z0-9_.]nil(?![A-Za-z0-9_])"#,
                    rule: "UI-53", fix: "leave `.tint(_:)` off, and apply it only to the view whose tint changes"),
    ]

    /// Underscored members and types, and the runtime calls that reach Apple's private classes: `._name`
    /// after anything but `self` (a property wrapper's storage), on its own line too. The patterns spell
    /// out their edges: `Regex`'s `\b` reads `a.b` as one word, and it has no lookbehind for `self`.
    static let privateAPI: [LintPattern] = [
        LintPattern(id: "underscored API", regex: #"(^|[^f]|[^l]f|[^e]lf|[^s]elf)\._[A-Za-z]|(^|[^A-Za-z0-9_])_(UI|NS|SwiftUI)[A-Z]|_printChanges\("#,
                    rule: "UI-13", fix: "a public API, or a wrapper in `Kit/Adaptations.swift` that waits for one"),
        LintPattern(id: "runtime lookup", regex: #"NS(ClassFromString|SelectorFromString)\(|\.value\(forKey: *""#,
                    rule: "UI-13", fix: "a public API; never look up Apple's classes or keys by name"),
    ]

    /// Swift concurrency instead, except after the frame commits, which says why (SWIFT-6).
    static let mainQueue: [LintPattern] = [
        LintPattern(id: "DispatchQueue.main", regex: #"DispatchQueue\.main(?![A-Za-z0-9_])"#, rule: "SWIFT-6",
                    fix: "`@MainActor` or `await MainActor.run`; an exception in `LintAllowlist` says why"),
    ]

    /// Text written out with `verbatim:` skips the String Catalog.
    static let uncatalogedText: [LintPattern] = [
        LintPattern(id: "verbatim text", regex: #"Text\(verbatim: *"[^"\\]*[A-Za-z]"#, rule: "SWIFT-8",
                    fix: "`Text(\"…\", bundle: .module)` or `String(localized:bundle:comment:)`"),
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

    /// The file with its `#Preview` blocks and the `#if DEBUG` part of a conditional blanked out
    /// (its `#else` part is kept), keeping its line numbers: the code a release build ships.
    var outsidePreviews: SourceFile {
        var lines: [String] = []
        var start: Int?
        var opened = false
        var level = 0
        var debugDepth = 0
        var conditionals = 0
        for line in code {
            let directive = line.trimmingCharacters(in: .whitespaces)
            if directive.hasPrefix("#if") {
                conditionals += 1
                if debugDepth == 0, directive == "#if DEBUG" { debugDepth = conditionals }
            } else if directive.hasPrefix("#else") || directive.hasPrefix("#elseif") {
                if debugDepth == conditionals { debugDepth = 0; lines.append(""); continue }
            } else if directive.hasPrefix("#endif") {
                if debugDepth == conditionals { debugDepth = 0; conditionals -= 1; lines.append(""); continue }
                conditionals -= 1
            }
            if start == nil, line.contains("#Preview") { start = level; opened = false }
            let hidden = start != nil || debugDepth > 0
            let opens = line.filter { $0 == "{" }.count
            level += opens - line.filter { $0 == "}" }.count
            if opens > 0 { opened = true }
            if let first = start, opened, level <= first { start = nil }
            lines.append(hidden ? "" : line)
        }
        return SourceFile(path: path, code: lines)
    }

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
