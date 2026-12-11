// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import TipKit
@testable import ForgeUI

private func fixtures() throws -> GuidanceContent {
    let url = try #require(Bundle.module.url(forResource: "Fixtures/Guidance", withExtension: nil))
    return try GuidanceContent.load(from: url)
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
    #expect(try fixtures().entries == GuidanceContent.previewSample.entries)
}

@Test func problemsFindBrokenLinks() {
    let entry = GuidanceEntry(id: "t", kind: .tip, title: .init(key: "k", default: "T"),
                              actions: [.init(id: "a", title: .init(key: "k", default: "A"), help: "missing", perform: "x")])
    let problems = GuidanceContent(entries: [entry]).problems()
    #expect(problems.contains { $0.contains("help page missing") })
    #expect(problems.contains { $0.contains("exactly one") })
}

@Test func textFallsBackToTheDefault() {
    #expect(GuidanceText(key: "guidance.no.such.key", default: "Hello").resolved() == "Hello")
}

@Test func rulesReadEventsAndFacts() throws {
    let rule = try JSONDecoder().decode(GuidanceRule.self, from: Data("""
        {"all": [{"event": "slice.finished", "atLeast": 2, "withinDays": 7},
                 {"not": {"fact": "printer.configured", "is": true}},
                 {"any": [{"fact": "projects.count", "atLeast": 3}, {"fact": "slicer", "is": "orca"}]}]}
        """.utf8))
    let now = Date(timeIntervalSince1970: 1_000_000)
    var signals = GuidanceSignals()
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
    #expect(GuidanceSignals().satisfies(.fact("printer.configured", is: .bool(false))))
}

@Test func eventsKeepABoundedHistory() {
    var signals = GuidanceSignals()
    for _ in 0..<(GuidanceSignals.eventHistory + 10) { signals.donate("x") }
    #expect(signals.events["x"]?.count == GuidanceSignals.eventHistory)
}

@MainActor @Test func tipsBecomeEligibleAndTheSwitchHidesThem() throws {
    let suite = "forge.guidance.tests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let guidance = Guidance(content: try fixtures(), defaults: defaults)
    #expect(guidance.eligibleTips.isEmpty)
    guidance.set("printer.canEmergencyStop", to: true)
    guidance.donate("printer.opened")
    guidance.donate("printer.opened")
    #expect(guidance.eligibleTips == ["sample.holdToStop"])
    #expect(GuidanceTip.eligible.wrappedValue == ["sample.holdToStop"])
    guidance.showsTips = false
    #expect(GuidanceTip.eligible.wrappedValue.isEmpty)

    let reloaded = Guidance(content: try fixtures(), defaults: defaults)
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
