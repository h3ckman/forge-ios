// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// A file on its way to the preflight, as the value a page pushes (`navigationDestination(item:)`).
/// Two routes are the same push only when they're the same value: equality is by `id`, so the
/// G-code's bytes are never compared or hashed.
struct PreflightRoute: Hashable, Identifiable {
    let id = UUID()
    let filename: String
    let data: Data
    let requirements: PrintRequirements

    static func == (lhs: PreflightRoute, rhs: PreflightRoute) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
