// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The dashboard's two columns: one above the other in a compact window or at the accessibility
/// sizes; side by side, the hero leading, in a regular one. `AnyLayout` switches between them
/// without rebuilding the columns (SWIFTUI-25), so the camera and the chart keep running through
/// a resize. After the Gallery's Printer Dashboard scene.
struct PrinterDashboardColumns<Leading: View, Trailing: View>: View {
    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = sizeClass == .regular && !typeSize.isAccessibilitySize
            ? AnyLayout(HStackLayout(alignment: .top, spacing: Tokens.Spacing.l))
            : AnyLayout(VStackLayout(spacing: Tokens.Spacing.l))
        layout {
            VStack(spacing: Tokens.Spacing.l) { leading }.frame(maxWidth: .infinity)
            VStack(spacing: Tokens.Spacing.l) { trailing }.frame(maxWidth: .infinity)
        }
    }
}
