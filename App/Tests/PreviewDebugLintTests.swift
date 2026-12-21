// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing

/// SWIFT-10: a `#Preview` that names a symbol declared only inside `#if DEBUG` sits inside
/// `#if DEBUG` too, or the Release build (an archive) fails to compile. Scans every Swift file in
/// `App/Sources` and `Extensions/`, leaving out the tests, which never reach a Release build: the
/// names declared only in the DEBUG part of an `#if DEBUG` (functions, properties, types, and
/// initializers by their first label), then each `#Preview` outside one. A hit fails with its
/// `file:line` and the name.
@Suite("Preview debug lint") struct PreviewDebugLintTests {
    static let folders = ["App/Sources", "Extensions"]

    @Test func previewsUsingDebugOnlyCodeAreDebugOnly() throws {
        let sources = try Self.sources()
        let debugOnly = Source.debugOnlyNames(in: sources)
        #expect(!debugOnly.isEmpty, "found no DEBUG-only declarations: the scan is broken")
        var hits: [String] = []
        for source in sources {
            for preview in source.previewsOutsideDebug {
                let used = Source.names(usedIn: preview.text).intersection(debugOnly)
                for name in used.sorted() {
                    hits.append("\(source.path):\(preview.line): #Preview uses DEBUG-only \(name)")
                }
            }
        }
        #expect(hits.isEmpty, "wrap these previews in #if DEBUG with the code they use (SWIFT-10):\n\(hits.joined(separator: "\n"))")
    }

    @Test func flagsAPreviewOutsideDebug() {
        let model = Source(path: "Model.swift", lines: [
            "struct Model {",
            "    #if DEBUG",
            "    init(previewPhase phase: Int) {}",
            "    static func sample() -> Model { Model(previewPhase: 1) }",
            "    #else",
            "    static let releaseOnly = 1",
            "    #endif",
            "}",
        ])
        let view = Source(path: "View.swift", lines: [
            "#Preview(\"Bad\") {",
            "    ModelView(model: Model(previewPhase: 2))",
            "}",
            "#if DEBUG",
            "#Preview(\"Good\") {",
            "    ModelView(model: .sample())",
            "}",
            "#endif",
            "#Preview(\"Fine\") {",
            "    // Model(previewPhase: 3) in a comment",
            "    Text(\"sample\")",
            "}",
        ])
        let debugOnly = Source.debugOnlyNames(in: [model, view])
        #expect(debugOnly == ["previewPhase:", "sample"])
        let previews = view.previewsOutsideDebug
        #expect(previews.map(\.line) == [1, 9])
        #expect(Source.names(usedIn: previews[0].text).intersection(debugOnly) == ["previewPhase:"])
        #expect(Source.names(usedIn: previews[1].text).intersection(debugOnly).isEmpty)
    }

    @Test func aNameAlsoDeclaredOutsideDebugIsFine() {
        let source = Source(path: "Both.swift", lines: [
            "#if DEBUG",
            "extension Model { static let shared = Model() }",
            "#endif",
            "extension Store { static let shared = Store() }",
        ])
        #expect(Source.debugOnlyNames(in: [source]).isEmpty)
    }

    // MARK: Reading the source

    static let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static func sources() throws -> [Source] {
        let rootPath = root.standardizedFileURL.path + "/"
        var paths: [String] = []
        for folder in folders {
            let urls = FileManager.default.enumerator(at: root.appending(path: folder), includingPropertiesForKeys: nil)?
                .compactMap { $0 as? URL } ?? []
            paths += urls.filter { $0.pathExtension == "swift" }
                .map { $0.standardizedFileURL.path.replacingOccurrences(of: rootPath, with: "") }
        }
        #expect(!paths.isEmpty, "no Swift files under \(root.path)")
        return try paths.sorted().map { path in
            let text = try String(contentsOf: root.appending(path: path), encoding: .utf8)
            return Source(path: path, lines: text.components(separatedBy: "\n"))
        }
    }

    struct Source {
        let path: String
        let lines: [String]

        /// Whether each line is in the DEBUG part of an `#if DEBUG` (at any depth). An `#if`
        /// whose condition names `DEBUG` without negating it opens a DEBUG part; its `#else`
        /// leaves it, and an `#if !DEBUG`'s `#else` enters one.
        var debugLines: [Bool] {
            struct Branch { var debug: Bool; var notDebug: Bool; var inElse = false
                var isDebugPart: Bool { inElse ? notDebug : debug }
            }
            var stack: [Branch] = []
            var result: [Bool] = []
            for line in lines {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("#if ") {
                    let condition = trimmed.dropFirst(4)
                    let notDebug = condition.contains("!DEBUG")
                    stack.append(Branch(debug: condition.contains("DEBUG") && !notDebug, notDebug: notDebug))
                } else if trimmed.hasPrefix("#elseif"), !stack.isEmpty {
                    stack[stack.count - 1] = Branch(debug: false, notDebug: false)
                } else if trimmed.hasPrefix("#else"), !stack.isEmpty {
                    stack[stack.count - 1].inElse = true
                } else if trimmed.hasPrefix("#endif") {
                    _ = stack.popLast()
                }
                result.append(stack.contains { $0.isDebugPart })
            }
            return result
        }

        /// Names declared in this file, split by whether the declaration is in a DEBUG part.
        /// An initializer is named by its first label, with its colon (`previewPhase:`).
        var declarations: (debug: Set<String>, other: Set<String>) {
            let debug = debugLines
            var inDebug = Set<String>(), outside = Set<String>()
            for (index, line) in lines.enumerated() {
                let code = Self.code(line)
                var names = Set(code.matches(of: Self.declaration).map { String($0.output.2) })
                names.formUnion(code.matches(of: Self.initializer).map { String($0.output.1) + ":" })
                if debug[index] { inDebug.formUnion(names) } else { outside.formUnion(names) }
            }
            return (inDebug, outside)
        }

        /// Each `#Preview` outside a DEBUG part: its first line and its code, comments and string
        /// literals taken out.
        var previewsOutsideDebug: [(line: Int, text: String)] {
            let debug = debugLines
            var found: [(line: Int, text: String)] = []
            var current: (line: Int, text: String, depth: Int)?
            for (index, line) in lines.enumerated() {
                if current == nil, line.trimmingCharacters(in: .whitespaces).hasPrefix("#Preview"), !debug[index] {
                    current = (index + 1, "", 0)
                }
                guard var preview = current else { continue }
                let code = Self.code(line)
                preview.text += code + "\n"
                preview.depth += code.count { $0 == "{" } - code.count { $0 == "}" }
                if preview.depth <= 0, code.contains("}") {
                    found.append((preview.line, preview.text))
                    current = nil
                } else {
                    current = preview
                }
            }
            return found
        }

        static func debugOnlyNames(in sources: [Source]) -> Set<String> {
            var debug = Set<String>(), other = Set<String>()
            for source in sources {
                let found = source.declarations
                debug.formUnion(found.debug)
                other.formUnion(found.other)
            }
            return debug.subtracting(other)
        }

        /// The identifiers a preview's code names, and its argument labels with their colons.
        static func names(usedIn text: String) -> Set<String> {
            var names = Set(text.matches(of: identifier).map { String($0.output) })
            names.formUnion(text.matches(of: label).map { String($0.output.1) + ":" })
            return names
        }

        static var declaration: Regex<(Substring, Substring, Substring)> { /\b(func|var|let|struct|class|enum|actor|typealias|protocol)\s+([A-Za-z_][A-Za-z0-9_]*)/ }
        /// An initializer's declaration, not a call such as `.init(name:)` or `self.init(`.
        static var initializer: Regex<(Substring, Substring)> { /(?:^|[^.\w])init\??\s*\(\s*([A-Za-z][A-Za-z0-9_]*)\b/ }
        static var identifier: Regex<Substring> { /[A-Za-z_][A-Za-z0-9_]*/ }
        static var label: Regex<(Substring, Substring)> { /([A-Za-z_][A-Za-z0-9_]*)\s*:/ }

        /// A line without its `//` comment and with each string literal emptied.
        static func code(_ line: String) -> String {
            var result = ""
            var inString = false
            var previous: Character?
            for char in line {
                if inString {
                    if char == "\"", previous != "\\" { inString = false; result.append(char) }
                } else if char == "\"" {
                    inString = true
                    result.append(char)
                } else if char == "/", previous == "/" {
                    result.removeLast()
                    break
                } else {
                    result.append(char)
                }
                previous = previous == "\\" && char == "\\" ? nil : char
            }
            return result
        }
    }
}
