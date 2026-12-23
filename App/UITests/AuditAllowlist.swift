// SPDX-License-Identifier: AGPL-3.0-only
import XCTest

/// The accessibility audit's accepted findings (`AccessibilityAuditUITests`), like the Gallery's
/// `LintAllowlist`: each names where it shows, what the audit says and why it's accepted. An
/// entry that matches nothing in a run fails, so the list only shrinks.
enum AuditAllowlist {
    struct Entry: Sendable {
        /// The screen it shows on; nil for every screen.
        let screen: AccessibilityAuditUITests.Screen?
        let type: XCUIAccessibilityAuditType
        /// The element's accessibility id, or its label when it has none.
        let element: String
        let reason: String
    }

    static let entries: [Entry] = []

    /// The entry that accepts an issue of `type` on `element` (its id or label) on `screen`.
    static func entry(for type: XCUIAccessibilityAuditType, element: String, on screen: AccessibilityAuditUITests.Screen) -> Int? {
        entries.firstIndex { ($0.screen == nil || $0.screen == screen) && $0.type == type && $0.element == element }
    }
}
