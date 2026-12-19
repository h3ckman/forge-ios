// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The printer's first camera as a tile with only its still's age on it, as Home shows its
/// cameras; a tap zooms it open into the live view. The still refreshes while the tile is on
/// screen. At the accessibility sizes the tile's name and age clip, so they sit under it.
struct PrinterCameraCardView: View {
    let camera: PrinterCamera
    let zoom: Namespace.ID
    let open: (PrinterCamera) -> Void
    @State private var isVisible = true
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        CameraStillFeedView(camera: camera, isActive: isVisible) { picture, state, age in
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Button { open(camera) } label: {
                    CameraTile(name: Text(camera.name), source: .thisPrinter, state: state,
                               age: typeSize.isAccessibilitySize ? nil : age) {
                        PrinterCameraPictureView(camera: camera, picture: picture, contentMode: .fill)
                    }
                }
                .buttonStyle(.plain)
                .zoomSource(id: camera.id, in: zoom)
                .accessibilityHint(Text("Opens the live view."))
                .accessibilityIdentifier("printer.camera")
                if typeSize.isAccessibilitySize {
                    Text(camera.name).font(.headline)
                    if let age { age.font(.caption).foregroundStyle(.secondary) }
                }
            }
        }
        .onScrollVisibilityChange { isVisible = $0 }
    }
}
