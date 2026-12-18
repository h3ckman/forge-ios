// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

extension Set {
    /// Whether the set holds `element`, writable: setting it inserts or removes. A `Toggle` binds to
    /// it straight from the set's state (`$ticked[contains: id]`), with no hand-made
    /// `Binding(get:set:)` (SWIFTUI-52).
    subscript(contains element: Element) -> Bool {
        get { contains(element) }
        set {
            if newValue { insert(element) } else { remove(element) }
        }
    }
}
