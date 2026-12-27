// SPDX-License-Identifier: AGPL-3.0-only
import ModelViewer
import SlicerKit
import simd

extension ModelViewer.MachineDefinition {
    /// The bed and height `printer` prints on, or nil when its profile doesn't say. The plate's bed
    /// starts at zero even where the printer's doesn't (the CR-6 SE's starts at 5 mm): both measure
    /// objects from the bed's middle, so only its size matters here.
    init?(_ printer: PrinterProfile) {
        guard let outline = printer.bedOutline, let first = outline.first, let height = printer.printableHeight else { return nil }
        self.init(name: printer.model ?? printer.name,
                  bedSize: outline.reduce(first, simd_max) - outline.reduce(first, simd_min), maxHeight: height)
    }
}
