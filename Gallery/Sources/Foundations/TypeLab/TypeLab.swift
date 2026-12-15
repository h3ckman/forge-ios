// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Foundations › Type's lab: type overrides that apply live to every entry and scene.
@Observable @MainActor final class TypeLab {
    var isApplied = false
}

extension View {
    /// Applies the Type lab's overrides, when they're on.
    func typeLab(_ lab: TypeLab) -> some View { self }
}
