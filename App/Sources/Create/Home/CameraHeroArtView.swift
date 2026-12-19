// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The camera hero's picture: the kit's drawn camera picture, still, with the guide frame
/// locked on the part. Drawn art, never a live feed, so the home asks for no camera (D-36).
struct CameraHeroArtView: View {
    var body: some View {
        Color.clear
            .aspectRatio(16 / 10, contentMode: .fit)
            .overlay { CaptureFeed(viewpoint: .standard) }
            .overlay {
                GuideFrame(phase: .locked)
                    .padding(.horizontal, Tokens.Spacing.xxl * 2)
                    .padding(.vertical, Tokens.Spacing.xl)
            }
            .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            // A picture, not words: the frame's check keeps its size as the text grows.
            .dynamicTypeSize(...DynamicTypeSize.large)
            .accessibilityHidden(true)
    }
}
