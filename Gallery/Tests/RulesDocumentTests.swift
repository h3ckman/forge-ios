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

    @Test func ruleAboveTheFirstTopicIsKept() {
        let document = RulesDocument(markdown: """
            # The rules

            What the rules are for.

            ### 9. Early
            Before any topic.
            **Check:** Review.

            ## Structure

            ### 1. One thing per screen
            A screen does one job.
            **Check:** Review.
            """)
        #expect(document.introduction == "What the rules are for.")
        #expect(document.topics.map(\.name) == ["The rules", "Structure"])
        #expect(document.rule(9)?.text == "Before any topic.")
        #expect(document.rule(9)?.check == "Review.")
        #expect(document.rule(9)?.topic == "The rules")
        #expect(document.rule(1)?.text == "A screen does one job.")
        #expect(document.rule(1)?.topic == "Structure")
    }

    @Test func ruleAboveTheFirstTopicOfAnUntitledPageGoesUnderRules() {
        let document = RulesDocument(markdown: "### 5. Early\nBefore any topic.\n**Check:** Review.\n")
        #expect(document.topics.map(\.name) == ["Rules"])
        #expect(document.rule(5)?.topic == "Rules")
        #expect(document.rule(5)?.text == "Before any topic.")
    }

    @Test func indexAndPartsReadAsOnePage() {
        let index = """
            # The rules

            What the rules are for.

            ## The parts
            - [Structure](ui-structure.md#structure) and [again](ui-structure.md), then [content](ui-content.md).
            """
        #expect(RulesDocument.partNames(index: index) == ["ui-structure", "ui-content"])
        let structure = "# Structure\n\n## Structure\n\n### 1. One\nText.\n**Check:** Review.\n"
        let content = "# Content\n\n## Content\n\n### 2. Two\nText.\n**Check:** Review.\n\n"
            + "## Structure\n\n### 3. Three\nText.\n**Check:** Review.\n"
        let document = RulesDocument(index: index, parts: [structure, content])
        #expect(document.title == "The rules")
        #expect(document.introduction == "What the rules are for.")
        #expect(document.topics.map(\.name) == ["Structure", "Content"])
        #expect(document.topics.map { $0.rules.map(\.number) } == [[1, 3], [2]])
    }

    @Test func bundledPagesHaveEveryRuleOnceWithATopicAndACheck() throws {
        let index = try #require(RulesDocument.bundledPage("ui"))
        let parts = RulesDocument.partNames(index: index)
        #expect(!parts.isEmpty)
        var headings: [Int] = []
        for part in parts {
            let markdown = try #require(RulesDocument.bundledPage(part), "\(part).md isn't bundled")
            headings += markdown.components(separatedBy: .newlines)
                .compactMap { $0.wholeMatch(of: /### (\d+)\..*/).flatMap { Int($0.1) } }
        }
        let bundled = RulesDocument.bundled
        let numbers = bundled.rules.map(\.number)
        #expect(numbers.sorted() == headings.sorted())
        // Pinned on purpose: adding or retiring a UI rule is a deliberate change, made here too.
        #expect(numbers.sorted() == Array(1...54))
        for rule in bundled.rules {
            #expect(!rule.topic.isEmpty, "UI-\(rule.number) has no topic")
            #expect(!rule.check.isEmpty, "UI-\(rule.number) has no Check line")
        }
        #expect(bundled.topics.map(\.name) == ["Structure", "Presentation", "Content", "Color and glass",
                                               "Type and symbols", "Motion", "Accessibility"])
        #expect(!bundled.introduction.isEmpty)
        #expect(!bundled.introduction.contains("---"))
    }
}
