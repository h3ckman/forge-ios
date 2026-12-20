// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing

/// The glossary's banned words (forge `docs/plans/ui-overhaul/04-words.md`, *How it lands*) in
/// the text the rebuilt screens show: every string literal in their Swift files, outside
/// comments, previews, translators' comments, accessibility ids, symbol names and
/// interpolations. A hit fails with its `file:line`; a word that's right where it stands goes in
/// `allowlist`, with why.
@Suite("Glossary lint") struct GlossaryLintTests {
    /// The overhaul's rebuilt screens: whole folders, and the rebuilt files in folders that
    /// still hold old ones. A new file in a rebuilt folder is checked without a change here.
    /// The extensions (share sheet, Quick Look, thumbnails, widgets) are checked whole.
    static let rebuiltFolders = [
        "App/Sources/Create/Camera", "App/Sources/Create/Describe", "App/Sources/Create/Generators", "App/Sources/Create/Home",
        "App/Sources/Create/Scan", "App/Sources/Create/Typing", "App/Sources/Discover/Home", "App/Sources/Library",
        "App/Sources/ModelPage", "App/Sources/Plate", "App/Sources/Shell", "Extensions",
    ]
    static let rebuiltFiles = [
        "App/Sources/Intents/OpenCameraIntent.swift",
        "App/Sources/Search/AppRouter+TakeSearchQuery.swift", "App/Sources/Search/AppSearchField.swift",
        "App/Sources/Search/SearchDestinations.swift", "App/Sources/Search/SearchLandingView.swift",
        "App/Sources/Search/SearchPageView.swift", "App/Sources/Search/SearchRecents.swift",
        "App/Sources/Search/SearchRecentsListView.swift", "App/Sources/Search/SearchResultsLayout.swift",
        "App/Sources/Search/SearchResultsView.swift", "App/Sources/Search/SearchRoute.swift", "App/Sources/Search/SearchScope.swift",
        "App/Sources/Settings/SettingsCreateSection.swift", "App/Sources/Shared/CategoryLook.swift",
        "App/Sources/Shared/CategoryTileView.swift", "App/Sources/System/Preferences+Create.swift",
    ]

    /// Words that are right where they stand: (the banned word, the text it's in, why).
    static let allowlist: [(word: String, text: String, why: String)] = [
        ("Prints", "Sell Prints", "a license's term for printed objects, as Creative Commons and the sites word it; not G-code"),
    ]

    @Test func rebuiltScreensUseTheGlossary() throws {
        var hits: [String] = []
        for file in try Self.rebuiltSources() {
            for text in file.texts {
                for word in BannedWord.all where word.matches(text.text) {
                    if Self.allowlist.contains(where: { $0.word == word.name && text.text.contains($0.text) }) { continue }
                    hits.append("\(file.path):\(text.line): \(word.name) in \"\(text.text)\"")
                }
            }
        }
        #expect(hits.isEmpty, "banned words (forge 04-words); use the glossary's word, or allowlist it with why:\n\(hits.joined(separator: "\n"))")
    }

    @Test func everyRebuiltPlaceExists() throws {
        let fm = FileManager.default
        for path in Self.rebuiltFolders + Self.rebuiltFiles {
            #expect(fm.fileExists(atPath: Self.root.appending(path: path).path), "\(path) is gone: update the list")
        }
    }

    @Test(arguments: [
        ("Workspace", "Open the Workspace"), ("Save for Later", "Save for later"), ("Keep", "Keep this plate?"),
        ("Keep", "A plate you keep when closing it waits here."),
        ("Send to printer", "Send to Printer"), ("Prints", "Prints"), ("Machine", "Machine profile"), ("Capture", "New Capture"),
        ("Forge", "Forge needs the camera"), ("Open on the Plate", "Open on the Plate"), ("Add to Library", "Add to Library"),
    ])
    func flags(_ name: String, _ text: String) throws {
        let word = try #require(BannedWord.all.first { $0.name == name })
        #expect(word.matches(text), "\(name) should flag \"\(text)\"")
    }

    @Test(arguments: [
        "Thingforge", "Object Capture images saved", "Keep Proportions", "Keep on This Device", "prints in 2h",
        "Print…", "G-code", "Save Plate", "Workshop", "Print… puts their models on the plate, and Download keeps their models",
    ])
    func passes(_ text: String) {
        for word in BannedWord.all { #expect(!word.matches(text), "\(word.name) shouldn't flag \"\(text)\"") }
    }

    @Test func textsLeaveOutWhatPeopleDontRead() {
        let file = Source(path: "Sample.swift", lines: [
            #"Text("Hello \(machine.name)", tableName: "Plate", comment: "Plate: the machine")"#,
            #"    .accessibilityIdentifier("create.camera.last-capture")"#,
            #"Label("Done", systemImage: "keep")  // Workspace"#,
            "// Text(\"Workspace\")",
            "#Preview(\"Forge\") {",
            "    Text(\"Workspace\")",
            "}",
            #"Text("Discard \(plate?.title ?? "")?")"#,
        ])
        #expect(file.texts.map(\.text) == ["Hello  ", "Plate", "Done", "Discard  ?"])
        #expect(file.texts.map(\.line) == [1, 1, 3, 8])
    }

    // MARK: The words

    struct BannedWord: Sendable {
        let name: String
        /// Every pattern must match (case-insensitive unless `caseSensitive`).
        let patterns: [String]
        var caseSensitive = false
        /// Text taken out first: a name that holds the word rightly.
        var except: [String] = []

        func matches(_ text: String) -> Bool {
            var text = text
            for name in except { text = text.replacingOccurrences(of: name, with: "") }
            return patterns.allSatisfy { pattern in
                guard let regex = try? Regex(pattern) else { return false }
                return text.contains(caseSensitive ? regex : regex.ignoresCase())
            }
        }

        static let all: [BannedWord] = [
            BannedWord(name: "Workspace", patterns: [#"\bworkspaces?\b"#]),
            BannedWord(name: "Save for Later", patterns: [#"\bsave for later\b"#]),
            // Keep as what closing a plate does ("Keep this plate", "a plate you keep"), the word at
            // most one word from "plate"; Keep Proportions and keeping an AI value are fine.
            BannedWord(name: "Keep", patterns: [#"\bkeep(s|ing)?\W+(\w+\W+)?plates?\b|\bplates?\W+(\w+\W+)?keep(s|ing)?\b"#]),
            BannedWord(name: "Send to printer", patterns: [#"\bsend(s|ing)? (it )?to (the |your )?printer"#]),
            // "Prints" for G-code files: the word as a title. A sentence's "prints" is the verb or jobs.
            BannedWord(name: "Prints", patterns: [#"\bPrints\b"#], caseSensitive: true),
            BannedWord(name: "Machine", patterns: [#"\bmachines?\b"#]),
            BannedWord(name: "Capture", patterns: [#"\bcaptur(e|es|ed|ing)\b"#], except: ["Object Capture"]),
            BannedWord(name: "Forge", patterns: [#"\bForge\b"#], caseSensitive: true),
            BannedWord(name: "Open on the Plate", patterns: [#"\bopen on the plate\b"#]),
            BannedWord(name: "Add to Library", patterns: [#"\badd to library\b"#]),
        ]
    }

    // MARK: Reading the source

    static let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static func rebuiltSources() throws -> [Source] {
        let fm = FileManager.default
        var paths = rebuiltFiles
        let rootPath = root.standardizedFileURL.path + "/"
        for folder in rebuiltFolders {
            let urls = fm.enumerator(at: root.appending(path: folder), includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
            paths += urls.filter { $0.pathExtension == "swift" }.map { $0.standardizedFileURL.path.replacingOccurrences(of: rootPath, with: "") }
        }
        #expect(paths.count > rebuiltFiles.count, "no Swift files under \(root.path)")
        return try paths.filter { !$0.hasSuffix("Previews.swift") }.sorted().map { path in
            let text = try String(contentsOf: root.appending(path: path), encoding: .utf8)
            return Source(path: path, lines: text.components(separatedBy: "\n"))
        }
    }

    /// A Swift file's string literals, one line at a time.
    struct Source {
        let path: String
        let lines: [String]

        /// Literals whose argument label or call names something people don't read.
        static let unread = ["comment:", "accessibilityIdentifier(", "systemImage:", "systemName:", "Image("]
        /// A multi-line literal's quotes; its lines are left out (the rebuilt screens have none).
        static let multilineQuote = String(repeating: "\"", count: 3)

        /// The literals people may read, interpolations blanked, with their line numbers.
        var texts: [(line: Int, text: String)] {
            var found: [(line: Int, text: String)] = []
            var previewDepth: Int?
            for (index, line) in lines.enumerated() {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if previewDepth == nil, trimmed.hasPrefix("#Preview") { previewDepth = 0 }
                if let depth = previewDepth {
                    let next = depth + line.count { $0 == "{" } - line.count { $0 == "}" }
                    previewDepth = next <= 0 && line.contains("}") ? nil : next
                    continue
                }
                if trimmed.hasPrefix("//") || line.contains(Self.multilineQuote) { continue }
                for literal in Self.literals(in: line) where !Self.unread.contains(where: { literal.before.hasSuffix($0) }) {
                    found.append((index + 1, literal.text))
                }
            }
            return found
        }

        /// Each literal on a line, with the code before its opening quote (trimmed); stops at a
        /// `//` comment outside a literal.
        static func literals(in line: String) -> [(before: String, text: String)] {
            let chars = Array(line)
            var result: [(before: String, text: String)] = []
            var i = 0
            while i < chars.count {
                if chars[i] == "/", i + 1 < chars.count, chars[i + 1] == "/" { break }
                guard chars[i] == "\"" else { i += 1; continue }
                let before = String(chars[..<i]).trimmingCharacters(in: .whitespaces)
                var text = ""
                i += 1
                while i < chars.count, chars[i] != "\"" {
                    if chars[i] == "\\", i + 1 < chars.count {
                        if chars[i + 1] == "(" {
                            i = skipInterpolation(chars, from: i + 2)
                            text.append(" ")
                            continue
                        }
                        text.append(chars[i + 1])
                        i += 2
                        continue
                    }
                    text.append(chars[i])
                    i += 1
                }
                i += 1
                result.append((before, text))
            }
            return result
        }

        /// The index after an interpolation's closing parenthesis, skipping literals inside it.
        private static func skipInterpolation(_ chars: [Character], from start: Int) -> Int {
            var depth = 1
            var i = start
            var inString = false
            while i < chars.count, depth > 0 {
                let c = chars[i]
                if inString {
                    if c == "\\" { i += 1 } else if c == "\"" { inString = false }
                } else if c == "\"" {
                    inString = true
                } else if c == "(" {
                    depth += 1
                } else if c == ")" {
                    depth -= 1
                }
                i += 1
            }
            return i
        }
    }
}
