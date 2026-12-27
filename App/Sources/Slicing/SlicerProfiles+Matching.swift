// SPDX-License-Identifier: AGPL-3.0-only
import PrinterKit
import SlicerKit

/// Which of the slicer's printers, processes and filaments a plate starts with, as SlicerKit
/// answers it. A nil answer means that it can't tell, and the plate asks: never the next best.
extension SlicerProfiles {
    /// The model a plate starts with when there's no saved printer.
    static let startingModel = "Ender-3 Pro"

    /// The slicer's printer for a saved one: the one chosen for it before, else the one of its
    /// model and nozzle.
    func printer(for record: PrinterRecord?) -> String? {
        guard let record else { return library.matchingPrinter(vendor: nil, model: Self.startingModel)?.id }
        // Its name, or the engine's id for it.
        let chosen = record.machine.profile.flatMap { try? library.printer(named: $0) }
        return chosen?.id ?? recognizedPrinter(for: record)
    }

    /// The slicer's printer of a saved one's model and nozzle.
    func recognizedPrinter(for record: PrinterRecord) -> String? {
        guard let model = record.machine.model else { return nil }
        return library.matchingPrinter(vendor: nil, model: model, nozzleDiameter: record.hardware.nozzleDiameter)?.id
    }

    /// The slicer's printers of a saved one's model, for when that isn't enough to tell: another
    /// nozzle, or several that fit equally.
    func suggestedPrinters(for record: PrinterRecord) -> [ProfileChoice] {
        guard let model = record.machine.model, recognizedPrinter(for: record) == nil else { return [] }
        return library.printers(vendor: nil, model: model).map(ProfileChoice.init)
    }

    /// The picks for their printer: a process and a filament that it offers stay; else its standard
    /// process, and its filament of `material`.
    func completed(_ picks: ProfilePicks, material: String?) -> ProfilePicks {
        guard let printer = picks.printer.flatMap(profile) else { return picks }
        var picks = picks
        if !library.processes(for: printer).contains(where: { $0.id == picks.process }) {
            picks.process = library.defaultProcess(for: printer)?.id
        }
        if !library.filaments(for: printer).contains(where: { $0.id == picks.filament }) {
            picks.filament = material.flatMap { library.defaultFilament(for: printer, material: $0) }?.id
        }
        return picks
    }

    /// What a filament is made of; nil when the slicer doesn't say.
    func material(of filament: String) -> String? { library.filaments.first { $0.id == filament }?.material }
}
