// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

extension Binding where Value == String? {
    /// The text for a field: nil reads as empty, and an emptied field writes nil, so a record keeps
    /// "not set" rather than an empty string.
    var emptyAsNil: Binding<String> {
        Binding<String> { wrappedValue ?? "" } set: { wrappedValue = $0.isEmpty ? nil : $0 }
    }
}
