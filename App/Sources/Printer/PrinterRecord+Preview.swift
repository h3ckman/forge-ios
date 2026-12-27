// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import Foundation
import PrinterKit

extension PrinterRecord {
    /// A saved Klipper printer, for previews and snapshot tests.
    static let previewEnder = PrinterRecord(
        name: "Ender", connection: .init(connector: .moonraker, address: "forge-pi.local"),
        machine: MachineDefinition(model: "Ender-3 Pro", buildVolume: BuildVolume(x: 235, y: 235, z: 250), gcodeFlavor: "klipper"),
        hardware: HardwareSnapshot(nozzleDiameter: 0.4, nozzleMaterial: "Brass", loadedMaterial: "PLA", buildPlate: "Textured PEI")
    )

    /// A printer that the slicer has no profile for.
    static let previewUnknown = PrinterRecord(
        name: "Workshop", connection: .init(connector: .demo, address: ""),
        machine: MachineDefinition(model: "CORE One", buildVolume: BuildVolume(x: 250, y: 220, z: 270)))
}

#endif
