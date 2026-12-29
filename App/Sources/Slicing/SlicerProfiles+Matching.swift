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
        return chosenPrinter(for: record) ?? recognizedPrinter(for: record)
    }

    /// The slicer's printer that a person chose for the saved one.
    func chosenPrinter(for record: PrinterRecord) -> String? {
        // Its name, or the engine's id for it.
        let name = record.machine.otherProfiles?[library.source.engineID] ?? record.machine.profile
        return name.flatMap { try? library.printer(named: $0) }?.id
    }

    /// Whether the slicer has the saved printer, though the person may have to say which of several.
    func knows(_ record: PrinterRecord?) -> Bool {
        printer(for: record) != nil || record.map { !suggestedPrinters(for: $0).isEmpty } == true
    }

    /// Whether the slicer has the printer that `choice` is in another slicer's `profiles`.
    func knows(_ choice: String, of profiles: SlicerProfiles) -> Bool {
        guard let printer = profiles.profile(choice) else { return false }
        return library.matchingPrinter(for: printer) != nil
            || printer.model.map { !library.printers(vendor: printer.vendor, model: $0).isEmpty } == true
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

extension PrinterKit.MachineDefinition {
    /// Keeps the person's choice among a slicer's printers; `slicer` is nil for the default one.
    mutating func setProfile(_ name: String, slicer: String?) {
        guard let slicer else {
            profile = name
            return
        }
        otherProfiles = (otherProfiles ?? [:]).merging([slicer: name]) { $1 }
    }
}
