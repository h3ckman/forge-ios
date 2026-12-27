// SPDX-License-Identifier: AGPL-3.0-only
import SlicerKit

extension StandInSlicer {
    /// One printer with a few processes and filaments.
    static let catalog: SlicerProfiles = {
        let source = ProfileSource(engineID: "stand-in", folder: nil)
        let printer = PrinterProfile(
            id: "stand-in/ender-3-pro", name: "Ender-3 Pro 0.4 nozzle", vendor: "Creality", model: "Ender-3 Pro", nozzleDiameter: 0.4,
            defaultProcessID: "0.20 mm Standard", defaultFilamentID: "Generic PLA",
            bedOutline: [[0, 0], [220, 0], [220, 220], [0, 220]], printableHeight: 250, source: source)
        return SlicerProfiles(ProfileLibrary(
            source: source, printers: [printer],
            processes: ["0.12 mm Detail", "0.20 mm Standard", "0.28 mm Draft"].map {
                ProcessProfile(id: $0, name: $0, vendor: nil, compatiblePrinterIDs: nil, source: source)
            },
            filaments: ["PLA", "PETG", "TPU"].map { (material: String) in
                FilamentProfile(id: "Generic \(material)", name: "Generic \(material)", vendor: nil, material: material,
                                compatiblePrinterIDs: nil, source: source)
            }))
    }()
}
