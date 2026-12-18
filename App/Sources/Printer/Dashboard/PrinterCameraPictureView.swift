// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A camera's still, turned and mirrored as the camera is mounted; black until there's one.
struct PrinterCameraPictureView: View {
    let camera: PrinterCamera
    let picture: Image?
    let contentMode: ContentMode

    var body: some View {
        Color.black
            .overlay {
                if let picture {
                    picture
                        .resizable()
                        .aspectRatio(contentMode: contentMode)
                        .scaleEffect(x: camera.flipped ? -1 : 1, y: 1)
                        .rotationEffect(.degrees(Double(camera.quarterTurns) * 90))
                        .accessibilityLabel(Text("Latest picture from \(camera.name)"))
                }
            }
            .clipped()
    }
}
