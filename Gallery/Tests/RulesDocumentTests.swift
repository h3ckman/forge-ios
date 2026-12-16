// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
@testable import Gallery

/// `RulesDocument`'s parser: the page's shape, with and without a leading frontmatter block,
/// and the page bundled into this build.
@Suite("Rules document") struct RulesDocumentTests {
    private static let body = """
        # The rules

        **Status:** Current

        What the rules are for.

        ## Structure

        ### 1. One thing per screen
        A screen does one job.
        **Check:** Review.

        ### 2. Sheets for tasks
        A task opens in a sheet.
        **Check:** `SourceLintTests`.

        ## Content

        ### 3. Plain words
        Say it plainly.
        **Check:** Review.
        """

    private static let frontmatter = """
        ---
        id: ui
        owner: conventions
        ---
        """

    @Test func frontmatterDoesNotChangeTheRules() {
        let plain = RulesDocument(markdown: Self.body)
        let fronted = RulesDocument(markdown: Self.frontmatter + "\n" + Self.body)
        for document in [plain, fronted] {
            #expect(document.title == "The rules")
            #expect(document.introduction == "What the rules are for.")
            #expect(document.topics.map(\.name) == ["Structure", "Content"])
            #expect(document.rules.map(\.number) == [1, 2, 3])
        }
        #expect(fronted.rules.map(\.title) == plain.rules.map(\.title))
        #expect(fronted.rules.map(\.text) == plain.rules.map(\.text))
        #expect(fronted.rules.map(\.check) == plain.rules.map(\.check))
        #expect(fronted.rule(2)?.check == "`SourceLintTests`.")
    }

    @Test func introductionHoldsNoFrontmatter() {
        let fronted = RulesDocument(markdown: Self.frontmatter + "\n" + Self.body)
        #expect(!fronted.introduction.contains("---"))
        #expect(!fronted.introduction.contains("id:"))
        #expect(!fronted.introduction.contains("owner:"))
    }

    @Test func bundledPageHasEveryRuleAndTopic() throws {
        let url = try #require(Bundle.main.url(forResource: "ui", withExtension: "md"))
        let markdown = try String(contentsOf: url, encoding: .utf8)
        let headings = markdown.components(separatedBy: .newlines)
            .filter { $0.wholeMatch(of: /### \d+\..*/) != nil }
        let bundled = RulesDocument.bundled
        #expect(!headings.isEmpty)
        #expect(bundled.rules.count == headings.count)
        #expect(bundled.topics.map(\.name) == ["Structure", "Presentation", "Content", "Color and glass",
                                               "Type and symbols", "Motion", "Accessibility"])
        #expect(!bundled.introduction.isEmpty)
        #expect(!bundled.introduction.contains("---"))
    }
}
