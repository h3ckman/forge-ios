// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Which unit sizes show in. Automatic follows the region's measurement system; models are
/// always kept in millimeters (forge D-15).
enum LengthChoice: String, CaseIterable, Identifiable {
    case automatic, millimeters, inches

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .automatic: "Automatic"
        case .millimeters: "Millimeters"
        case .inches: "Inches"
        }
    }
}
