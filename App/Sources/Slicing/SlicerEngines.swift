// SPDX-License-Identifier: AGPL-3.0-only
import SlicerKit
import SlicerKitOrca
import SlicerKitPrusa

/// The slicing engines the app links. The only file that names an engine: everything else
/// sees `any SlicingEngine` or `any PlateSlicing` (forge D-27).
enum SlicerEngines {
    /// OrcaSlicer, the default engine.
    static let orca: any SlicingEngine = OrcaSlicerEngine()
    static let prusa: any SlicingEngine = PrusaSlicerEngine()

    /// The slicer a plate uses when it knows the plate's printer, and that of plates kept before
    /// there was a choice.
    static let `default`: any PlateSlicing = EngineSlicer(engine: orca)

    /// Every slicer a plate can use, the default one first.
    static let all: [any PlateSlicing] = [`default`, EngineSlicer(engine: prusa)]

    /// The check G-code passes before it's sent: SlicerKit's `GCodeGuard`.
    static let checker: (any GCodeChecking)? = GuardChecker()

    /// Each slicer's own notice and its libraries', for Settings › Licenses. The two share libraries,
    /// so PrusaSlicer's get the ids of their rows in SlicerKit's `third-party.json`.
    static func notices() throws -> [PackageNotice] {
        let orca = try SlicerKitOrcaLicenses.notices().map {
            PackageNotice(id: $0.id, name: $0.name, version: $0.version, license: $0.license, source: $0.source, text: $0.text)
        }
        let prusa = try SlicerKitPrusaLicenses.notices().map {
            PackageNotice(id: $0.id == "prusaslicer" ? "prusacore" : "prusa-\($0.id)", name: $0.name, version: $0.version,
                          license: $0.license, source: $0.source, text: $0.text)
        }
        return orca + prusa
    }
}
