// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Where an Object Capture session writes its photos and its checkpoint, inside the capture's
/// folder; set while the walk-around is on screen.
struct ObjectCaptureFolders: Identifiable {
    let images: URL
    let checkpoint: URL
    var id: URL { images }
}
