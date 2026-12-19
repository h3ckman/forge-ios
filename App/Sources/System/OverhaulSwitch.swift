// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Switches that keep rebuilt screens out of sight until they ship (forge D-67). Each is a
/// `UserDefaults` key, so Settings › Developer turns it on, and so does a launch argument for
/// the simulator and tests: `-overhaul.rebuilt YES`. When a phase ships, its switch goes, with
/// the screens it replaced, in the same change.
enum OverhaulSwitch: String, CaseIterable, Identifiable {
    /// Every screen the UI overhaul rebuilds: one switch for the whole overhaul
    /// (forge `docs/plans/ui-overhaul/phase-1.md` and `phase-2.md`).
    case rebuilt = "overhaul.rebuilt"

    var id: String { rawValue }

    /// The issue that ships the phase and removes its switch.
    var issue: String {
        switch self {
        case .rebuilt: "h3ckman/forge#212"
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .rebuilt: "Rebuilt Screens"
        }
    }

    var isOn: Bool { UserDefaults.standard.bool(forKey: rawValue) }
}
