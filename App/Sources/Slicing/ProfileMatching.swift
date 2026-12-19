// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// Picks the profiles a plate starts with: the machine from the saved printer (its record's
/// engine profile, else its model and nozzle), the engine's standard process, and the
/// filament: Settings' default material, else the one that's loaded. Choices the person
/// already made stay while they still apply.
enum ProfileMatching {
    /// The machine to fall back on with no saved printer: Alex's Ender-3 Pro, which is also
    /// the Workspace's default build volume.
    static let fallbackPrinterModel = "Ender-3 Pro"

    /// - Parameter defaultMaterial: Settings › Printing Defaults › Default Material; nil for the
    ///   printer's loaded material.
    static func selection(in profiles: SlicerProfiles, record: PrinterRecord?,
                          keeping current: ProfileSelection? = nil,
                          defaultMaterial: String? = UserDefaults.standard.string(forKey: Preferences.defaultMaterialKey))
        -> ProfileSelection? {
        guard let printer = printer(in: profiles, record: record, keeping: current?.printer) else { return nil }
        let processes = profiles.processes(for: printer.id)
        let filaments = profiles.filaments(for: printer.id)
        guard let process = choose(processes, keeping: current?.process, preferring: ["0.20mm standard", "standard", "0.20"]),
              let filament = choose(filaments, keeping: current?.filament,
                                    preferring: filamentPreferences(defaultMaterial: defaultMaterial,
                                                                    loaded: record?.hardware.loadedMaterial))
        else { return nil }
        return ProfileSelection(printer: printer.id, process: process.id, filament: filament.id)
    }

    /// The engine's printer for a saved printer.
    static func printer(in profiles: SlicerProfiles, record: PrinterRecord?, keeping current: String? = nil) -> ProfileChoice? {
        if let current, let kept = profiles.printer(current) { return kept }
        if let id = record?.machine.profile,
           let exact = profiles.printers.first(where: { $0.id == id || $0.name == id }) {
            return exact
        }
        let nozzle = record?.hardware.nozzleDiameter ?? 0.4
        let model = record?.machine.model ?? fallbackPrinterModel
        let wanted = normalized(model)
        let matches = profiles.printers.filter { printer in
            let names = [printer.model, printer.name].compactMap { $0 }.map(normalized)
            return names.contains { $0.contains(wanted) }
        }
        // Exact model before a longer one ("Ender-3 Pro" before "Ender-3 Pro S1"), then the nozzle.
        let ranked = matches.sorted { a, b in
            let ea = a.model.map(normalized)?.hasSuffix(wanted) == true, eb = b.model.map(normalized)?.hasSuffix(wanted) == true
            if ea != eb { return ea }
            let na = abs((a.nozzleDiameter ?? 0.4) - nozzle), nb = abs((b.nozzleDiameter ?? 0.4) - nozzle)
            if na != nb { return na < nb }
            return a.name.count < b.name.count
        }
        return ranked.first ?? profiles.printers.first
    }

    /// The filament names to look for, from the default material, else the loaded one, else PLA.
    static func filamentPreferences(defaultMaterial: String?, loaded: String?) -> [String] {
        let material = ([defaultMaterial, loaded].compactMap(\.self).first { !$0.isEmpty } ?? "PLA").lowercased()
        return ["generic \(material) @system", "generic \(material)", material]
    }

    /// The current choice if it's still offered, else the first matching a preference in
    /// order (case-insensitive substring), else the first.
    private static func choose(_ choices: [ProfileChoice], keeping current: String?, preferring: [String]) -> ProfileChoice? {
        if let current, let kept = choices.first(where: { $0.id == current }) { return kept }
        for preference in preferring {
            if let match = choices.first(where: { $0.name.lowercased().hasPrefix(preference) })
                ?? choices.first(where: { $0.name.lowercased().contains(preference) }) {
                return match
            }
        }
        return choices.first
    }

    /// Lowercased letters and digits only: "Ender-3 Pro" and "Ender3 Pro" compare equal.
    static func normalized(_ s: String) -> String {
        String(s.lowercased().unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) })
    }
}
