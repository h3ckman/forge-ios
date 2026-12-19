// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The Color vision switch: the whole window in luminance only, so every color pairing can be
/// judged without hue (rule 42). Simulating the dichromacies needs a filter iOS doesn't offer
/// publicly over UIKit-backed views (`docs/ui/gallery.md`, "Tune"; #278).
enum ColorVision: String, CaseIterable, Identifiable, Sendable {
    case none, grayscale
    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .none: "None"
        case .grayscale: "Grayscale"
        }
    }

    /// What it is, for the sheet.
    var note: LocalizedStringResource {
        switch self {
        case .none: "Colors as they are"
        case .grayscale: "Luminance only"
        }
    }

    /// How much of the color `grayscale(_:)` takes away: a value, so switching keeps every
    /// page's state (rule 53).
    var grayscaleAmount: Double {
        switch self {
        case .none: 0
        case .grayscale: 1
        }
    }
}

extension View {
    /// Draws this view as `vision` shows it.
    func colorVision(_ vision: ColorVision) -> some View {
        grayscale(vision.grayscaleAmount)
    }
}
