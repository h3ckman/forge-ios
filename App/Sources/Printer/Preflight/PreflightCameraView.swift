// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The bed camera's still under the bed check: one picture with its age, and New Picture for
/// another, so the person looks at the bed as it is now. It doesn't refresh by itself: the
/// tick says "I've looked at this picture". At the accessibility sizes the tile's name and age
/// clip, so they sit under it, as on the Printer tab's camera card.
struct PreflightCameraView: View {
    let camera: PrinterCamera
    /// A new feed for each picture asked for.
    @State private var request = UUID()
    /// Fetching until a picture arrives, then holding it.
    @State private var wantsPicture = true
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            CameraStillFeedView(camera: camera, isActive: wantsPicture) { picture, state, age in
                CameraTile(name: Text(camera.name), source: .thisPrinter, state: state,
                           age: typeSize.isAccessibilitySize ? nil : age) {
                    PrinterCameraPictureView(camera: camera, picture: picture, contentMode: .fit)
                }
                .onChange(of: state, initial: true) { _, state in
                    if state == .snapshots { wantsPicture = false }
                }
                if typeSize.isAccessibilitySize {
                    Text(camera.name).font(.headline)
                    if let age { age.font(.caption).foregroundStyle(.secondary) }
                }
            }
            .id(request)
            .accessibilityIdentifier("preflight.camera")
            Button("New Picture", systemImage: "arrow.clockwise") {
                request = UUID()
                wantsPicture = true
            }
            .actionButton(.secondary)
            .accessibilityIdentifier("preflight.camera.new-picture")
        }
        .padding(.vertical, Tokens.Spacing.xs)
    }
}
