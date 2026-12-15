// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension View {
    /// Gives a `Form`, `List` or `NavigationStack` a height on its stage (`.fill` for a form or
    /// list). The stage sits in a scroll view, which proposes no height, and a scrolling
    /// container then has nothing to fill; on a card, which proposes a size, it takes that size
    /// instead. The height grows with Dynamic Type, so the largest sizes still show the rows.
    func formsStageHeight(_ ideal: CGFloat) -> some View {
        modifier(FormsStageHeight(ideal: ideal))
    }
}

private struct FormsStageHeight: ViewModifier {
    @ScaledMetric(relativeTo: .body) private var scale = 1.0
    let ideal: CGFloat

    func body(content: Content) -> some View {
        content
            .frame(minHeight: 0, idealHeight: ideal * scale, maxHeight: .infinity)
    }
}
