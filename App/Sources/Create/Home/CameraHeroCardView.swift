// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Create's first card: the camera's two ways in, Measure a Part and Scan an Object, under its
/// drawn picture. A card, not a card button, since it holds two real buttons (SWIFTUI-36); each
/// button is the zoom source of the camera it opens.
struct CameraHeroCardView: View {
    let zoom: Namespace.ID
    let measure: () -> Void
    let scan: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        GroupBox {
            if verticalSizeClass == .compact && !typeSize.isAccessibilitySize {
                // A phone on its side: the picture beside the words.
                HStack(alignment: .top, spacing: Tokens.Spacing.l) {
                    CameraHeroArtView().frame(maxWidth: .infinity)
                    words.frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                    art
                    words
                }
            }
        }
        .groupBoxStyle(.card())
    }

    @ViewBuilder private var art: some View {
        if typeSize.isAccessibilitySize {
            CameraHeroArtView()
                .containerRelativeFrame(.horizontal) { width, _ in width / 3 }
        } else {
            CameraHeroArtView()
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text("Measure or Scan with the Camera", tableName: "Create", comment: "Create's home: the camera card's title")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("Measure a part to make one that fits, or scan an object to copy its shape.", tableName: "Create",
                     comment: "Create's home: what the camera does")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            if typeSize.isAccessibilitySize {
                VStack(spacing: Tokens.Spacing.s) { buttons }
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Tokens.Spacing.s) { buttons }
                    VStack(spacing: Tokens.Spacing.s) { buttons }
                }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        Button(action: measure) {
            Label { Text("Measure a Part", tableName: "Create", comment: "Create's home: opens the camera to measure") } icon: {
                Image(systemName: "camera.viewfinder")
            }
        }
        .actionButton(.primary, fillsWidth: true)
        .zoomSource(id: CreateCameraRequest.partSource, in: zoom)
        .accessibilityIdentifier("create.camera.part")
        Button(action: scan) {
            Label { Text("Scan an Object", tableName: "Create", comment: "Create's home: opens the camera to scan") } icon: {
                Image(systemName: "view.3d")
            }
        }
        .actionButton(.secondary, fillsWidth: true)
        .zoomSource(id: CreateCameraRequest.scanSource, in: zoom)
        .accessibilityIdentifier("create.camera.scan")
    }
}
