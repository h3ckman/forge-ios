// SPDX-License-Identifier: AGPL-3.0-only
import XCTest

/// The accessibility audit's accepted findings (`AccessibilityAuditUITests`), like the Gallery's
/// `LintAllowlist`: each names where it shows, what the audit says and why it's accepted. An
/// entry that matches nothing in a run of a look it's for fails, so the list only shrinks.
enum AuditAllowlist {
    typealias Screen = AccessibilityAuditUITests.Screen
    typealias Look = AccessibilityAuditUITests.Look

    /// How an entry names its element.
    enum Element: Sendable {
        /// The element's accessibility id, or its whole label when it has none.
        case named(String)
        /// A label that starts this way, for labels that carry a live value ("Printing · 63%").
        case labelStartingWith(String)

        func matches(_ name: String) -> Bool {
            switch self {
            case .named(let whole): name == whole
            case .labelStartingWith(let start): name.hasPrefix(start)
            }
        }
    }

    struct Entry: Sendable {
        /// The screen it shows on; nil for every screen.
        let screen: Screen?
        let type: XCUIAccessibilityAuditType
        let element: Element
        /// The looks it shows in: a contrast finding can be one look's only.
        let looks: Set<Look>
        let reason: String
    }

    static let entries: [Entry] = []

    /// The entry that accepts an issue of `type` on `element` (its id or label) on `screen` in `look`.
    static func entry(for type: XCUIAccessibilityAuditType, element: String, on screen: Screen, in look: Look) -> Int? {
        entries.firstIndex {
            ($0.screen == nil || $0.screen == screen) && $0.type == type && $0.looks.contains(look) && $0.element.matches(element)
        }
    }
}
