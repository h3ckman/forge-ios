// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import GCodeKit
import PrinterKit

extension PrintRequirements {
    /// What a G-code file says it needs, from its slicer header: nozzle and bed size.
    init(gcodeAt url: URL) {
        self.init()
        guard let metadata = try? GCodeDocument.metadata(contentsOf: url) else { return }
        nozzleDiameter = metadata.nozzleDiameter
        if let outline = metadata.bedShape, !outline.isEmpty {
            let xs = outline.map(\.x), ys = outline.map(\.y)
            bedWidth = xs.max()! - xs.min()!
            bedDepth = ys.max()! - ys.min()!
        }
    }
}
