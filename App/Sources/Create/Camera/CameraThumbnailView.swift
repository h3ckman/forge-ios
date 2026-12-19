// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit

/// The last photo, filling its frame; a dark fill before the first.
struct CameraThumbnailView: View {
    let url: URL?
    @State private var image: UIImage?

    var body: some View {
        Rectangle()
            .fill(Color(white: 0.2))
            .overlay {
                if let image { Image(uiImage: image).resizable().scaledToFill() }
            }
            .task(id: url) {
                guard let url else {
                    image = nil
                    return
                }
                image = await Task.detached { UIImage(contentsOfFile: url.path)?.preparingThumbnail(of: CGSize(width: 120, height: 120)) }.value
            }
            .accessibilityHidden(true)
    }
}
