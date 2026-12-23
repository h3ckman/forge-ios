// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Where RealityKit would draw, in snapshot tests: the bed's color and an outline.
struct CanvasPlaceholder: View {
    var body: some View {
        Color(white: 0.12)
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color(white: 0.4), lineWidth: 1)
                    .aspectRatio(1, contentMode: .fit)
                    .padding(60)
            }
            .accessibilityHidden(true)
    }
}
