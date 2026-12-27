// SPDX-License-Identifier: AGPL-3.0-only
import ModelViewer
import SlicerKit

/// The slicer's printers, and the processes and filaments meant for each, as plain values for the
/// plate. SlicerKit's library answers behind them which ones go together.
struct SlicerProfiles: Sendable {
    let printers: [ProfileChoice]
    let library: ProfileLibrary

    init(_ library: ProfileLibrary) {
        self.library = library
        printers = library.printers.map(ProfileChoice.init)
    }

    /// Until the slicer's profiles load.
    static let empty = SlicerProfiles(ProfileLibrary(source: ProfileSource(engineID: "none", folder: nil), printers: [], processes: [], filaments: []))

    func printer(_ id: String) -> ProfileChoice? { printers.first { $0.id == id } }

    func processes(for printer: String) -> [ProfileChoice] {
        profile(printer).map { library.processes(for: $0).map(ProfileChoice.init) } ?? []
    }

    func filaments(for printer: String) -> [ProfileChoice] {
        profile(printer).map { library.filaments(for: $0).map(ProfileChoice.init) } ?? []
    }

    func profile(_ id: String) -> PrinterProfile? { library.printers.first { $0.id == id } }
}

private extension ProfileChoice {
    init(_ printer: PrinterProfile) {
        self.init(id: printer.id, name: printer.name, vendor: printer.vendor, model: printer.model,
                  nozzleDiameter: printer.nozzleDiameter, machine: ModelViewer.MachineDefinition(printer))
    }

    init(_ process: ProcessProfile) {
        self.init(id: process.id, name: process.name, vendor: process.vendor)
    }

    init(_ filament: FilamentProfile) {
        self.init(id: filament.id, name: filament.name, vendor: filament.vendor, material: filament.material)
    }
}
