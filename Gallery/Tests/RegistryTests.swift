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
        #expect(rules.topics.map(\.name) == ["Structure", "Presentation", "Content", "Color and glass", "Type and symbols",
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

    /// A variant that narrows the states keeps some, in the entry's order, starting with the
    /// entry's default, so opening it on the default state always works.
    @Test func everyVariantsStatesAreTheEntrys() {
        for entry in Registry.all {
            for variant in entry.variants {
                let states = entry.states(for: variant)
                #expect(states.first == entry.defaultState, "\(entry.id) · \(variant.id) doesn't start with the entry's default state")
                #expect(states == entry.states.filter(states.contains), "\(entry.id) · \(variant.id) has a state the entry lacks, or out of order")
            }
        }
    }

    /// The entry page offers each variant only its own states, so every state of the entry must
    /// belong to some variant, or it can't be reached in the Gallery.
    @Test func everyStateIsReachable() {
        for entry in Registry.all {
            let shown = Set(entry.variants.flatMap { entry.states(for: $0) })
            for state in entry.states {
                #expect(shown.contains(state), "\(entry.id): no variant shows the \(state.rawValue) state")
            }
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

    /// The spec's native table (forge `docs/plans/ui-overhaul/phase-0/gallery.md`, "Native entries (0a)").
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

    /// Rule 49: every public style in ForgeUI is shown by some entry, named in its `builtFrom`
    /// or `snippet` by type or by its short form (`.buttonStyle(.shutter)`).
    @Test func everyPublicStyleHasAnEntry() throws {
        let styles = try PublicStyle.inForgeUI()
        #expect(!styles.isEmpty)
        let shown = Registry.all.flatMap { $0.builtFrom + [$0.snippet] }.joined(separator: "\n")
        for style in styles where LintAllowlist.stylesPendingAnEntry[style.name] == nil {
            let forms = [style.name] + style.shortForms.map { ".\(style.modifier)(.\($0)" }
            #expect(forms.contains { shown.contains($0) },
                    "\(style.path): \(style.name) has no Gallery entry (rule 49). Name it in an entry's builtFrom or snippet.")
        }
        for name in LintAllowlist.stylesPendingAnEntry.keys {
            #expect(styles.contains { $0.name == name }, "LintAllowlist: \(name) isn't a public ForgeUI style; remove its entry.")
        }
    }

    @Test func searchTokensParse() {
        let token = SearchToken(typed: "rule:7 ")
        #expect(token?.kind == .rule)
        #expect(token?.value == "7")
        #expect(SearchToken(typed: "rule:7") == nil)
        #expect(SearchToken(typed: "color:red ") == nil)
    }

    @Test func sampleLanguagesChangeText() {
        #expect(SampleLanguage.english.transform("Printer") == "Printer")
        #expect(SampleLanguage.long.transform("Printer") == "Drucker")
        #expect(SampleLanguage.pseudo.transform("Printer").hasPrefix("[Prîñ"))
        #expect(SampleLanguage.arabic.transform("Printer") == "الطابعة")
    }
}

/// A public style in ForgeUI: `public struct <Name>: <Kind>Style`, with its short forms from
/// `extension <Kind>Style where Self == <Name>`.
private struct PublicStyle {
    let name: String
    let path: String
    /// The modifier that applies it: `buttonStyle` for a `ButtonStyle`.
    let modifier: String
    var shortForms: [String] = []

    static func inForgeUI() throws -> [PublicStyle] {
        var styles: [String: PublicStyle] = [:]
        var shortForms: [String: [String]] = [:]
        for file in try SourceFile.files(under: "Packages/ForgeUI/Sources") {
            var extending: String?
            for line in file.code {
                if let match = line.firstMatch(of: /public +struct +(\w+) *:[^{]*?\b(\w+Style)\b/) {
                    let kind = String(match.2)
                    let base = kind == "PrimitiveButtonStyle" ? "ButtonStyle" : kind
                    styles[String(match.1)] = PublicStyle(name: String(match.1), path: file.path,
                                                          modifier: base.prefix(1).lowercased() + base.dropFirst())
                } else if let match = line.firstMatch(of: /extension +\w+Style +where +Self *== *(\w+)/) {
                    extending = String(match.1)
                } else if line.hasPrefix("}") {
                    extending = nil
                } else if let name = extending, let match = line.firstMatch(of: /static +(?:var|func) +(\w+)/) {
                    shortForms[name, default: []].append(String(match.1))
                }
            }
        }
        return styles.values.map { style in
            var style = style
            style.shortForms = shortForms[style.name] ?? []
            return style
        }.sorted { $0.name < $1.name }
    }
}
