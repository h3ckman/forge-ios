// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Light or dark: the device's setting, or always one of them, for a bright or dim workshop.
/// The camera and the 3D views stay dark whichever is chosen.
enum AppearanceChoice: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: Self { self }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .system: "Match Device"
        case .light: "Light"
        case .dark: "Dark"
        }
    }
}
