// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import SlicerKit
import Testing
@testable import Forge

/// App code works with any slicer (CONV-3): only the files listed here name one, and none holds a
/// setting's name in a slicer's own words.
@Suite("Slicer-neutral code") struct SlicerNeutralLintTests {
    /// Files that may name a slicer, each with why.
    static let allowed: [String: String] = [
        "App/Sources/Slicing/SlicerEngines.swift": "the one place that links the slicers",
        "App/Sources/Settings/Licenses/LicenseCatalog.swift": "groups the notices by the slicer they came with",
        "App/Sources/Settings/Licenses/LicenseCatalog+SampleData.swift": "sample notices with the slicers' ids",
        "App/Sources/Settings/Licenses/LicenseGroup.swift": "the groups' titles",
        "App/Sources/Settings/Licenses/SettingsLicensesView.swift": "says whose slicers the app uses",
        "App/Sources/ProblemReports/ReportContextTags.swift": "a report's words are literals, so nothing a person typed can reach it",
        "App/Sources/ProblemReports/ProblemReports.swift": "the slicer's version in a report",
        "App/Sources/ProblemReports/ProblemReportSamples.swift": "a sample report",
    ]

    /// A file's setting that only looks like a slicer's own.
    static let allowedSettings: [String: String] = [
        // In the sample project's made-up slice record, whose slicer is "Thingforge sample".
        "App/Sources/Demo/DemoContent.swift": "spiral_mode",
    ]

    @Test("Every exception is still a file")
    func exceptionsExist() {
        for path in Array(Self.allowed.keys) + Self.allowedSettings.keys {
            #expect(FileManager.default.fileExists(atPath: GlossaryLintTests.root.appending(path: path).path), "\(path) is gone: update the list")
        }
    }

    @Test("Only the listed files link or name a slicer")
    func names() throws {
        for source in try GlossaryLintTests.checkedSources() where Self.allowed[source.path] == nil {
            for found in Self.slicersNamed(in: source.lines) { Issue.record("\(source.path):\(found.line): \(found.text)") }
        }
    }

    @Test("No setting goes by a slicer's own name for it")
    func settings() async throws {
        var own: Set<String> = []
        for engine in [SlicerEngines.orca, SlicerEngines.prusa] { own.formUnion(try await engine.settingsSchema.settings.map(\.key.rawValue)) }
        #expect(own.count > 300, "the schemas are empty, so this checks nothing")
        // SlicerKit's shared settings mean the same in every slicer. A single word, such as "notes", is anyone's.
        own.subtract(CommonSetting.allCases.map(\.rawValue))
        own = own.filter { $0.contains("_") }
        for source in try GlossaryLintTests.checkedSources() {
            for found in Self.literals(in: source.lines) where own.contains(found.text) && Self.allowedSettings[source.path] != found.text {
                Issue.record("\(source.path):\(found.line): \(found.text)")
            }
        }
    }

    @Test("It finds an import, a comparison and a name", arguments: [
        ("import SlicerKitPrusa", 1), ("if slicer.id == \"prusaslicer\" {", 1), ("Text(\"OrcaSlicer's profiles\")", 1),
        ("import SlicerKit", 0), ("// as OrcaSlicer does", 0), ("Text(name, comment: \"such as OrcaSlicer\")", 0),
    ])
    func finds(line: String, count: Int) {
        #expect(Self.slicersNamed(in: [line]).count == count)
    }

    // MARK: Reading a file

    private static func slicersNamed(in lines: [String]) -> [(line: Int, text: String)] {
        let imports = lines.enumerated().filter { $0.element.contains(/^\s*(@\w+\s+)?import\s+(SlicerKit|)(Orca|Prusa)/) }
            .map { (line: $0.offset + 1, text: $0.element) }
        return imports + literals(in: lines).filter { $0.text.contains(/(?i)orca|prusa-?(slicer|core)/) }
    }

    /// The string literals, but for the notes to translators.
    private static func literals(in lines: [String]) -> [(line: Int, text: String)] {
        lines.enumerated().filter { !$0.element.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.flatMap { index, line in
            GlossaryLintTests.Source.literals(in: line).filter { !$0.before.hasSuffix("comment:") }.map { (line: index + 1, text: $0.text) }
        }
    }
}
