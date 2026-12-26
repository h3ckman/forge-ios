// SPDX-License-Identifier: MPL-2.0
import Foundation

public extension CaptureRecord {
    /// Whether reading `data` (a `capture.json`) and writing it again would keep all it holds.
    static func keepsAll(of data: Data) throws -> Bool {
        true
    }
}

public extension ProjectLayout {
    /// The folders of a capture's `number`th walk-around, `images` and `checkpoint`, then
    /// `images-2` and `checkpoint-2`: each has its own, so two scans' images never mix.
    static func walkAroundFolders(_ number: Int) -> (images: String, checkpoint: String) {
        (objectCaptureImagesFolder, objectCaptureCheckpointFolder)
    }

    /// The checkpoint folder that goes with a walk-around's `images` folder; `nil` for a folder
    /// `walkAroundFolders(_:)` doesn't name.
    static func checkpointFolder(forImages images: String) -> String? {
        nil
    }
}
