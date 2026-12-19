// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The camera's controls on a phone on its side (compact height): the top bar, then the describe
/// field beside Type, the coaching, and the lens and scan line low on the leading side; the
/// mode switch over the tray in a column on the trailing edge, clear of the feed's middle.
struct CameraSideLayoutView<TopBar: View, Describe: View, Coaching: View, AboveTray: View, Column: View>: View {
    @ViewBuilder let topBar: TopBar
    @ViewBuilder let describe: Describe
    @ViewBuilder let coaching: Coaching
    @ViewBuilder let aboveTray: AboveTray
    @ViewBuilder let column: Column

    var body: some View {
        HStack(alignment: .top, spacing: Tokens.Spacing.m) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                topBar
                describe
                coaching.frame(maxWidth: .infinity)
                Spacer(minLength: 0)
                aboveTray.frame(maxWidth: .infinity)
            }
            column
                .frame(maxHeight: .infinity)
        }
        .padding(.horizontal)
        .padding(.vertical, Tokens.Spacing.s)
    }
}
