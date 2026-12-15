// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
@testable import Gallery

/// The registry is the one list, so its own shape is checked: every entry has an id, a rule,
/// a variant and a state; every rule it cites exists; the spec's native entries are all there.
@Suite("Registry") @MainActor struct RegistryTests {
    private let rules = RulesDocument.bundled

    @Test func rulesPageIsBundledAndNumberedWithoutGaps() {
        #expect(!rules.topics.isEmpty)
        // A rule added later takes the next number and sits in its topic, so numbers run in
        // order within a topic and have no gaps overall.
        #expect(rules.rules.map(\.number).sorted() == Array(1...rules.rules.count))
        #expect(rules.topics.map(\.name) == ["Structure", "Presentation", "Content", "Colour and glass", "Type and symbols",
                                             "Motion", "Accessibility"])
        for rule in rules.rules {
            #expect(!rule.text.isEmpty, "rule \(rule.number) has no text")
            #expect(!rule.check.isEmpty, "rule \(rule.number) names no check")
        }
    }

    @Test func idsAreUniqueAndStable() {
        let ids = Registry.all.map(\.id)
        #expect(Set(ids).count == ids.count, "duplicate ids: \(ids.filter { id in ids.filter { $0 == id }.count > 1 })")
        for id in ids {
            #expect(id.wholeMatch(of: /(native|kit|pattern|scene)\.[a-z0-9-]+/) != nil, "\(id) isn't layer.kebab-case")
        }
    }

    @Test func everyEntryIsComplete() {
        for entry in Registry.all {
            #expect(!entry.rules.isEmpty, "\(entry.id) cites no rule")
            #expect(!entry.variants.isEmpty, "\(entry.id) has no variant")
            #expect(!entry.states.isEmpty, "\(entry.id) has no state")
            #expect(Set(entry.variants.map(\.id)).count == entry.variants.count, "\(entry.id) repeats a variant id")
            #expect(Set(entry.states).count == entry.states.count, "\(entry.id) repeats a state")
            #expect(Set(entry.controls.map(\.id)).count == entry.controls.count, "\(entry.id) repeats a control id")
            #expect(!entry.builtFrom.isEmpty, "\(entry.id) names no native parts")
            #expect(!entry.snippet.isEmpty, "\(entry.id) has no snippet")
            #expect(!entry.platforms.isEmpty, "\(entry.id) runs nowhere")
            #expect(entry.layer == .native ? entry.id.hasPrefix("native.") : !entry.id.hasPrefix("native."),
                    "\(entry.id)'s id doesn't match its layer")
        }
    }

    @Test func everyCitedRuleExists() {
        for entry in Registry.all {
            for number in entry.rules {
                #expect(rules.rule(number) != nil, "\(entry.id) cites rule \(number), which doesn't exist")
            }
        }
    }

    @Test func everyGroupHasEntries() {
        for group in EntryGroup.allCases {
            #expect(!Registry.entries(in: group).isEmpty, "\(group) is empty")
        }
    }

    /// The spec's native table (forge `docs/plans/polish/phase-0/gallery.md`, "Native entries (0a)").
    @Test(arguments: [
        "native.tab-bar", "native.tab-bar-choice", "native.split-view", "native.navigation-bar", "native.toolbars", "native.search",
        "native.keyboard-shortcuts", "native.hover-effects", "native.window-sizes",
        "native.list-styles", "native.rows", "native.swipe-actions", "native.selection", "native.disclosure-groups", "native.sections",
        "native.lazy-grids", "native.shelves",
        "native.progress", "native.gauges", "native.charts",
        "native.text-fields", "native.toggles", "native.sliders", "native.steppers", "native.date-pickers", "native.color-picker",
        "native.photo-file-pickers",
        "native.menus", "native.context-menus", "native.pickers",
        "native.sheets", "native.full-screen-cover", "native.inspector", "native.popover", "native.alerts",
        "native.confirmation-dialogs", "native.share-sheet",
        "native.tips", "native.content-unavailable", "native.placeholders", "native.sensory-feedback",
        "native.glass-buttons", "native.glass-effect", "native.glass-morphing", "native.background-extension",
        "native.media-placeholders", "native.camera-placeholder",
        "native.live-activity", "native.widgets", "native.control-center",
    ])
    func specEntryExists(_ id: String) {
        #expect(Registry.entry(id) != nil)
    }

    @Test func searchTokensParse() {
        let token = SearchToken(typed: "rule:7 ")
        #expect(token?.kind == .rule)
        #expect(token?.value == "7")
        #expect(SearchToken(typed: "rule:7") == nil)
        #expect(SearchToken(typed: "colour:red ") == nil)
    }

    @Test func sampleLanguagesChangeText() {
        #expect(SampleLanguage.english.transform("Printer") == "Printer")
        #expect(SampleLanguage.long.transform("Printer") == "Drucker")
        #expect(SampleLanguage.pseudo.transform("Printer").hasPrefix("[Prîñ"))
        #expect(SampleLanguage.arabic.transform("Printer") == "الطابعة")
    }
}
