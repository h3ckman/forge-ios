// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Names for what a scan adds to a project (forge `docs/scanning.md`, D-19).
public extension ProjectLayout {
    /// The reconstructed model inside a capture folder.
    static let reconstructedModelFile = "model.usdz"
    /// What the Mac helper writes when it reconstructs at higher detail (D-19).
    static let macModelFile = "model_raw.usdz"
    /// The capture's request to the Mac helper.
    static let reconstructionRequestFile = "request.json"

    /// `v1`, `v2`, …: the first iteration folder name `exists` says is free.
    static func nextIterationFolder(exists: (String) -> Bool) -> String {
        var n = 1
        while exists("v\(n)") { n += 1 }
        return "v\(n)"
    }
}

/// How much detail a reconstruction asks for, in `PhotogrammetrySession`'s terms. iPhone and
/// iPad reconstruct at `reduced`; the Mac helper at `full` or `raw` (D-08, D-19).
public enum ReconstructionDetail: String, Codable, Sendable, CaseIterable {
    case reduced, medium, full, raw
}

/// `request.json` in a capture folder: asks the Mac helper (D-19) to reconstruct this capture
/// at higher detail and write the model beside it. The phone writes it; the helper reads it,
/// works, and answers with `status.json`.
public struct ReconstructionRequest: Codable, Sendable, Hashable {
    public static let currentFormat = 1

    public var format: Int
    public var requested: Date
    public var detail: ReconstructionDetail
    /// The images, relative to the capture folder: `images` (Object Capture) or `photos`.
    public var images: String
    /// Further image folders merged into the same capture (photos added to an Object Capture).
    public var moreImages: [String]?
    /// Object Capture's checkpoint folder, which speeds the Mac's reconstruction up.
    public var checkpoint: String?
    /// Where the helper writes the model, relative to the capture folder.
    public var output: String

    public init(requested: Date = .now, detail: ReconstructionDetail, images: String, moreImages: [String]? = nil, checkpoint: String? = nil,
                output: String = ProjectLayout.macModelFile) {
        self.format = Self.currentFormat
        self.requested = requested
        self.detail = detail
        self.images = images
        self.moreImages = moreImages
        self.checkpoint = checkpoint
        self.output = output
    }
}
