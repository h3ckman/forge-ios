// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import TipKit
@testable import ForgeUI

private func fixtures() throws -> GuideContent {
    let url = try #require(Bundle.module.url(forResource: "Fixtures/AppGuides", withExtension: nil))
    return try GuideContent.load(from: url)
}

@Test func loadsEntriesAndHelpPages() throws {
    let content = try fixtures()
    #expect(content.entries.keys.sorted() == ["sample.checkPrinter", "sample.holdToStop"])
    #expect(content.helpPages["sample-discovery"]?.title == "Printer discovery")
    #expect(content.entries["sample.checkPrinter"]?.steps.map(\.id) == ["connect", "discovery", "camera"])
    #expect(content.entries["sample.checkPrinter"]?.steps[0].skippable == true)
    #expect(content.problems().isEmpty, "\(content.problems())")
}

@Test func theSamplesMatchThePreviews() throws {
    #expect(try fixtures().entries == GuideContent.previewSample.entries)
}

@Test func problemsFindBrokenLinks() {
    let entry = GuideEntry(id: "t", kind: .tip, title: .init(key: "k", default: "T"),
                              actions: [.init(id: "a", title: .init(key: "k", default: "A"), help: "missing", perform: "x")])
    let problems = GuideContent(entries: [entry]).problems()
    #expect(problems.contains { $0.contains("help page missing") })
    #expect(problems.contains { $0.contains("exactly one") })
}

@Test func textFallsBackToTheDefault() {
    #expect(GuideText(key: "guides.no.such.key", default: "Hello").resolved() == "Hello")
}

@Test func rulesReadEventsAndFacts() throws {
    let rule = try JSONDecoder().decode(GuideRule.self, from: Data("""
        {"all": [{"event": "slice.finished", "atLeast": 2, "withinDays": 7},
                 {"not": {"fact": "printer.configured", "is": true}},
                 {"any": [{"fact": "projects.count", "atLeast": 3}, {"fact": "slicer", "is": "orca"}]}]}
        """.utf8))
    let now = Date(timeIntervalSince1970: 1_000_000)
    var signals = GuideSignals()
    signals.facts["slicer"] = .string("orca")
    signals.donate("slice.finished", at: now.addingTimeInterval(-30 * 86_400))
    signals.donate("slice.finished", at: now)
    #expect(!signals.satisfies(rule, now: now))  // one within the week
    signals.donate("slice.finished", at: now)
    #expect(signals.satisfies(rule, now: now))
    signals.facts["printer.configured"] = .bool(true)
    #expect(!signals.satisfies(rule, now: now))
    #expect(signals.satisfies(nil))
}

@Test func anUnsetFactCountsAsFalse() {
    #expect(GuideSignals().satisfies(.fact("printer.configured", is: .bool(false))))
}

@Test func eventsKeepABoundedHistory() {
    var signals = GuideSignals()
    for _ in 0..<(GuideSignals.eventHistory + 10) { signals.donate("x") }
    #expect(signals.events["x"]?.count == GuideSignals.eventHistory)
}

@MainActor @Test func tipsBecomeEligibleAndTheSwitchHidesThem() throws {
    let suite = "forge.appGuides.tests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let guides = AppGuides(content: try fixtures(), defaults: defaults)
    #expect(guides.eligibleTips.isEmpty)
    guides.set("printer.canEmergencyStop", to: true)
    guides.donate("printer.opened")
    guides.donate("printer.opened")
    #expect(guides.eligibleTips == ["sample.holdToStop"])
    #expect(GuideTip.eligible.wrappedValue == ["sample.holdToStop"])
    guides.showsTips = false
    #expect(GuideTip.eligible.wrappedValue.isEmpty)

    let reloaded = AppGuides(content: try fixtures(), defaults: defaults)
    #expect(!reloaded.showsTips)
    #expect(reloaded.eligibleTips == ["sample.holdToStop"])  // signals persist on the device
}

@Test func helpMarkdownBecomesBlocks() {
    let blocks = HelpView.blocks("""
        # Title
        First line
        continues here.

        ## Section
        - one
        * two
        1. first
        """)
    #expect(blocks == [.paragraph("First line continues here."), .heading(2, "Section"), .item("•", "one"),
                       .item("•", "two"), .item("1.", "first")])
}

@Test func walkthroughStepsDecodeChoicesAndRules() throws {
    let entry = try JSONDecoder().decode(GuideEntry.self, from: Data("""
        {"id": "w", "kind": "walkthrough", "title": {"key": "t", "default": "Welcome"},
         "finishEarly": {"key": "e", "default": "Just start"}, "outro": {"key": "o", "default": "Done."},
         "footer": {"key": "wf", "default": "New projects save on this device."},
         "steps": [
           {"id": "about", "title": {"key": "a", "default": "A"}, "message": {"key": "m", "default": "M"},
            "next": {"key": "n", "default": "Set up"}, "skippable": false},
           {"id": "ai", "title": {"key": "a", "default": "A"}, "message": {"key": "m", "default": "M"},
            "choiceFact": "setup.ai", "footer": {"key": "f", "default": "Later in Settings."},
            "choices": [
              {"id": "forge", "title": {"key": "c", "default": "Forge's model"}, "perform": "ai.useForgeModel",
               "detail": "ai.forgeModel.downloadSize", "when": {"fact": "ai.forgeModel.offered", "is": true}},
              {"id": "printer", "title": {"key": "c", "default": "Find it"}, "opens": "printer.add"}]},
           {"id": "links", "title": {"key": "a", "default": "A"}, "message": {"key": "m", "default": "M"},
            "when": {"fact": "links.offered", "is": true}}]}
        """.utf8))
    #expect(entry.kind == .walkthrough)
    #expect(entry.finishEarly?.defaultValue == "Just start")
    #expect(entry.footer?.defaultValue == "New projects save on this device.")
    #expect(entry.texts.map(\.defaultValue).contains("New projects save on this device."))
    #expect(entry.steps[0].next?.defaultValue == "Set up" && entry.steps[0].skippable == false)
    #expect(entry.steps[1].choices.map(\.id) == ["forge", "printer"])
    #expect(entry.steps[1].choices[0].detail == "ai.forgeModel.downloadSize")
    #expect(entry.steps[1].choices[1].opens == "printer.add")
    #expect(entry.steps[2].when == .fact("links.offered", is: .bool(true)))
    #expect(entry.texts.map(\.defaultValue).contains("Later in Settings."))
    #expect(GuideContent(entries: [entry]).problems().isEmpty)
}

@Test func heroStepsDecodeRows() throws {
    let entry = try JSONDecoder().decode(GuideEntry.self, from: Data("""
        {"id": "w", "kind": "walkthrough", "title": {"key": "t", "default": "Welcome"},
         "steps": [
           {"id": "about", "style": "hero", "title": {"key": "a", "default": "Welcome"},
            "message": {"key": "m", "default": "Private."}, "next": {"key": "n", "default": "Continue"},
            "rows": [{"symbol": "sparkles", "title": {"key": "r1", "default": "Discover"},
                      "message": {"key": "r1m", "default": "Find models."}}]}]}
        """.utf8))
    let step = try #require(entry.steps.first)
    #expect(step.style == .hero)
    #expect(step.rows == [WalkthroughRow(symbol: "sparkles", title: .init(key: "r1", default: "Discover"),
                                         message: .init(key: "r1m", default: "Find models."))])
    #expect(entry.texts.map(\.defaultValue).contains("Find models."))
    #expect(GuideContent(entries: [entry]).problems().isEmpty)
}

@Test func problemsFindChoicesWithoutAFact() {
    let step = WalkthroughStep(id: "s", title: .init(key: "k", default: "S"), message: .init(key: "k", default: "M"),
                               choices: [GuideChoice(id: "c", title: .init(key: "k", default: "C"), perform: "a", opens: "b")])
    let entry = GuideEntry(id: "w", kind: .walkthrough, title: .init(key: "k", default: "W"), steps: [step])
    let problems = GuideContent(entries: [entry]).problems()
    #expect(problems.contains { $0.contains("no choiceFact") })
    #expect(problems.contains { $0.contains("both perform and opens") })
}

@MainActor @Test func appGuidesHandleTheirOwnTipsActions() async throws {
    let suite = "forge.appGuides.tests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let guides = AppGuides(content: try fixtures(), defaults: defaults)
    var asked: [String] = []
    guides.performAction = { asked.append($0); return true }
    #expect(await guides.perform(AppGuides.hideTipsAction))
    #expect(!guides.showsTips)
    #expect(await guides.perform(AppGuides.showTipsAction))
    #expect(guides.showsTips)
    #expect(await guides.perform("printer.add"))
    #expect(asked == ["printer.add"])
}

@Test func theBundledContentIsWholeAndInTheCatalog() throws {
    let content = GuideContent.bundled()
    #expect(content.entries["welcome"]?.kind == .walkthrough)
    #expect(content.helpPages["zeroconf"] != nil)
    #expect(content.problems().isEmpty, "\(content.problems())")
    for entry in content.entries.values {
        for text in entry.texts {
            #expect(text.key.hasPrefix("guides."), "\(entry.id): \(text.key)")
            let catalog = Bundle.forgeUI.localizedString(forKey: text.key, value: "MISSING", table: nil)
            #expect(catalog == text.defaultValue, "\(text.key) isn't in the String Catalog")
        }
    }
}

/// Every bundled help page opens to something: a title from its heading and at least one
/// block of text under it (forge-ios#61, pages opened blank from Settings › Help).
@Test(arguments: GuideContent.bundled().helpPages.values.sorted { $0.id < $1.id }.map(\.id))
func everyBundledHelpPageHasATitleAndText(_ id: String) throws {
    let page = try #require(GuideContent.bundled().helpPages[id])
    #expect(page.title != page.id, "\(id) has no # heading")
    #expect(!page.title.isEmpty)
    let blocks = HelpView.blocks(page.markdown)
    #expect(!blocks.isEmpty, "\(id) renders no text")
    #expect(blocks.contains { if case .paragraph = $0 { true } else { false } }, "\(id) has no paragraph")
}

/// Every help topic the content links to, from a tip, a walkthrough step or a page's
/// `forge-help://` link, is a bundled page.
@Test func everyBundledHelpLinkResolves() {
    let content = GuideContent.bundled()
    #expect(content.helpPages.count >= 9)
    let fromEntries = content.entries.values.flatMap { [$0.help] + $0.actions.map(\.help) + $0.steps.map(\.help) }.compactMap { $0 }
    let fromPages = content.helpPages.values.flatMap(\.links)
    #expect(!fromEntries.isEmpty && !fromPages.isEmpty)
    for topic in fromEntries + fromPages {
        #expect(content.helpPages[topic] != nil, "no help page \(topic)")
    }
}

@Test func pageLinksAreFoundAndCheckedAsProblems() {
    let page = HelpPage(id: "a", markdown: "# A\nSee [b](forge-help://b) and [gone](forge-help://gone).")
    #expect(page.links == ["b", "gone"])
    let problems = GuideContent(helpPages: [page, HelpPage(id: "b", markdown: "# B\nText.")]).problems()
    #expect(problems == ["help page a links to help page gone, which doesn't exist"])
}
