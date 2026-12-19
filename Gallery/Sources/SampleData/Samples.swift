// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The Gallery's sample data: made up, and ours (`docs/conventions/ui-presentation.md` rule 54). Printers, models,
/// prints and filaments, enough for any entry to look like Thingforge. Names pass through
/// `EntryContext.text(_:)` where an entry shows them, so the Language switch reaches them, and
/// the lists come sized for the Sample data switch and offline for Offline through
/// `context.printers` and its siblings (`Samples.printers(_:)` here).
enum Samples {
    struct Printer: Identifiable, Hashable, Sendable {
        enum State: String, Sendable { case idle, heating, printing, paused, done, error, offline }
        let id: String
        let name: String
        let model: String
        let connector: String
        let state: State
        let progress: Double
        let nozzle: Int
        let bed: Int
        let job: String?
        let minutesLeft: Int?
        let systemImage: String
        let color: Color
    }

    struct Model: Identifiable, Hashable, Sendable {
        let id: String
        let name: String
        let author: String
        let license: String
        let material: String
        let grams: Int
        let minutes: Int
        let systemImage: String
        let color: Color
        let added: String
    }

    struct Filament: Identifiable, Hashable, Sendable {
        let id: String
        let name: String
        let material: String
        let color: Color
        let remaining: Double
        let nozzle: Int
        let bed: Int
    }

    struct Print: Identifiable, Hashable, Sendable {
        enum Outcome: String, Sendable { case done, failed, canceled }
        let id: String
        let model: String
        let printer: String
        let outcome: Outcome
        let minutes: Int
        let date: String
    }

    static let printers: [Printer] = [
        Printer(id: "ender", name: "Ender 3 Pro", model: "Creality Ender 3 Pro", connector: "Moonraker", state: .printing,
                progress: 0.42, nozzle: 215, bed: 60, job: "tower.3mf", minutesLeft: 72, systemImage: "printer.fill", color: .orange),
        Printer(id: "voron", name: "Workshop Voron", model: "Voron 2.4 350", connector: "Moonraker", state: .heating,
                progress: 0, nozzle: 180, bed: 95, job: "gridfinity-bin.3mf", minutesLeft: 140, systemImage: "printer.fill", color: .red),
        Printer(id: "prusa", name: "Studio MK4", model: "Prusa MK4", connector: "OctoPrint", state: .idle,
                progress: 0, nozzle: 24, bed: 23, job: nil, minutesLeft: nil, systemImage: "printer", color: .blue),
        Printer(id: "bambu", name: "Desk P1S", model: "Bambu Lab P1S", connector: "Export", state: .paused,
                progress: 0.77, nozzle: 220, bed: 65, job: "cable-clip.gcode", minutesLeft: 18, systemImage: "printer.fill", color: .green),
        Printer(id: "garage", name: "Garage i3", model: "Custom i3", connector: "Moonraker", state: .offline,
                progress: 0, nozzle: 0, bed: 0, job: nil, minutesLeft: nil, systemImage: "printer.dotmatrix", color: .gray),
    ]

    static let models: [Model] = [
        Model(id: "benchy", name: "Benchy", author: "Workshop sample", license: "CC BY 4.0", material: "PLA", grams: 14, minutes: 52,
              systemImage: "sailboat.fill", color: .orange, added: "2026-12-12"),
        Model(id: "tower", name: "Temperature tower", author: "Thingforge", license: "CC0", material: "PETG", grams: 31, minutes: 118,
              systemImage: "building.columns.fill", color: .red, added: "2026-12-10"),
        Model(id: "cube", name: "Calibration cube", author: "Thingforge", license: "CC0", material: "PLA", grams: 8, minutes: 24,
              systemImage: "cube.fill", color: .blue, added: "2026-12-09"),
        Model(id: "bin", name: "Gridfinity bin", author: "Sample maker", license: "MIT", material: "PLA", grams: 42, minutes: 96,
              systemImage: "tray.fill", color: .teal, added: "2026-12-08"),
        Model(id: "clip", name: "Cable clip", author: "Workshop sample", license: "CC BY-SA 4.0", material: "TPU", grams: 3, minutes: 11,
              systemImage: "paperclip", color: .purple, added: "2026-12-05"),
        Model(id: "vase", name: "Spiral vase", author: "Sample maker", license: "CC BY-NC 4.0", material: "PLA Silk", grams: 61, minutes: 180,
              systemImage: "waterbottle.fill", color: .pink, added: "2026-12-01"),
        Model(id: "hook", name: "Wall hook", author: "Thingforge", license: "CC0", material: "PETG", grams: 12, minutes: 33,
              systemImage: "hanger", color: .indigo, added: "2026-11-28"),
        Model(id: "gear", name: "Planetary gear", author: "Sample maker", license: "CC BY 4.0", material: "PLA", grams: 27, minutes: 85,
              systemImage: "gearshape.2.fill", color: .yellow, added: "2026-11-20"),
    ]

    static let filaments: [Filament] = [
        Filament(id: "pla-orange", name: "Ember Orange", material: "PLA", color: .orange, remaining: 0.72, nozzle: 210, bed: 60),
        Filament(id: "petg-black", name: "Carbon Black", material: "PETG", color: Color(white: 0.12), remaining: 0.35, nozzle: 235, bed: 80),
        Filament(id: "tpu-blue", name: "Glacier Blue", material: "TPU", color: .cyan, remaining: 0.9, nozzle: 225, bed: 45),
        Filament(id: "pla-white", name: "Paper White", material: "PLA", color: Color(white: 0.95), remaining: 0.08, nozzle: 205, bed: 60),
        Filament(id: "asa-green", name: "Fern Green", material: "ASA", color: .green, remaining: 0.55, nozzle: 250, bed: 100),
    ]

    /// Each material's color in charts, after its spool, light enough to read on a dark card (rule 32).
    static let materialColors: [String: Color] = ["PLA": .orange, "PETG": Color(white: 0.35), "TPU": .cyan, "PLA Silk": .pink,
                                                  "ASA": .green]

    static let prints: [Print] = [
        Print(id: "p1", model: "Benchy", printer: "Ender 3 Pro", outcome: .done, minutes: 52, date: "2026-12-13"),
        Print(id: "p2", model: "Gridfinity bin", printer: "Workshop Voron", outcome: .done, minutes: 96, date: "2026-12-12"),
        Print(id: "p3", model: "Spiral vase", printer: "Studio MK4", outcome: .failed, minutes: 41, date: "2026-12-11"),
        Print(id: "p4", model: "Cable clip", printer: "Desk P1S", outcome: .canceled, minutes: 4, date: "2026-12-10"),
        Print(id: "p5", model: "Wall hook", printer: "Ender 3 Pro", outcome: .done, minutes: 33, date: "2026-12-09"),
    ]

    /// Nozzle temperatures over the last half hour, a sample a minute, for charts.
    static let nozzleHistory: [(minute: Int, celsius: Double)] = (0..<30).map { minute in
        let warmup = min(1, Double(minute) / 8)
        return (minute, 24 + (215 - 24) * warmup + sin(Double(minute) * 0.9) * 1.6)
    }

    /// Bed temperatures over the same half hour.
    static let bedHistory: [(minute: Int, celsius: Double)] = (0..<30).map { minute in
        let warmup = min(1, Double(minute) / 5)
        return (minute, 23 + (60 - 23) * warmup + cos(Double(minute) * 0.7) * 0.8)
    }

    /// Filament used per day this week, in grams, for bar charts.
    static let gramsPerDay: [(day: String, grams: Int)] = [
        ("Mon", 42), ("Tue", 118), ("Wed", 0), ("Thu", 76), ("Fri", 203), ("Sat", 151), ("Sun", 64),
    ]
}

extension Samples {
    /// The printers as the conditions have them: none, these five, or two dozen; all offline
    /// when Offline is on.
    static func printers(_ conditions: SampleConditions) -> [Printer] {
        let list = sized(printers, conditions.density, busy: 24) { printer, copy in
            Printer(id: "\(printer.id)-\(copy)", name: "\(printer.name) \(copy)", model: printer.model, connector: printer.connector,
                    state: printer.state, progress: printer.progress, nozzle: printer.nozzle, bed: printer.bed, job: printer.job,
                    minutesLeft: printer.minutesLeft, systemImage: printer.systemImage, color: printer.color)
        }
        guard conditions.offline else { return list }
        return list.map { printer in
            Printer(id: printer.id, name: printer.name, model: printer.model, connector: printer.connector, state: .offline,
                    progress: 0, nozzle: 0, bed: 0, job: nil, minutesLeft: nil, systemImage: printer.systemImage, color: printer.color)
        }
    }

    /// The models as the conditions have them: none, these eight, or sixty.
    static func models(_ conditions: SampleConditions) -> [Model] {
        sized(models, conditions.density, busy: 60) { model, copy in
            Model(id: "\(model.id)-\(copy)", name: "\(model.name) \(copy)", author: model.author, license: model.license,
                  material: model.material, grams: model.grams, minutes: model.minutes, systemImage: model.systemImage,
                  color: model.color, added: model.added)
        }
    }

    /// The filaments as the conditions have them: none, these five, or two dozen.
    static func filaments(_ conditions: SampleConditions) -> [Filament] {
        sized(filaments, conditions.density, busy: 24) { filament, copy in
            Filament(id: "\(filament.id)-\(copy)", name: "\(filament.name) \(copy)", material: filament.material,
                     color: filament.color, remaining: filament.remaining, nozzle: filament.nozzle, bed: filament.bed)
        }
    }

    /// The print history as the conditions have it: none, these five, or sixty.
    static func prints(_ conditions: SampleConditions) -> [Print] {
        sized(prints, conditions.density, busy: 60) { print, copy in
            Print(id: "\(print.id)-\(copy)", model: print.model, printer: print.printer, outcome: print.outcome,
                  minutes: print.minutes, date: print.date)
        }
    }

    /// A sample date ("2026-12-12") as a date, at noon so no time zone moves its day.
    static func date(_ iso: String) -> Date? {
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar(identifier: .gregorian).date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }

    /// `list` for the density: empty, as it is, or repeated to `busy` items, each copy numbered by `copy`.
    private static func sized<Item>(_ list: [Item], _ density: SampleDensity, busy: Int,
                                    copy: (Item, Int) -> Item) -> [Item] {
        switch density {
        case .empty: return []
        case .typical: return list
        case .busy:
            return (0..<max(busy, list.count)).map { index in
                let item = list[index % list.count]
                let round = index / list.count
                return round == 0 ? item : copy(item, round + 1)
            }
        }
    }
}

extension EnvironmentValues {
    /// True on the stage and in snapshots, false on cards: an entry that presents (a sheet, an
    /// alert, a popover) presents itself on appearing when this is on, so its stage and
    /// snapshots show it presented, and Replay presents it again.
    @Entry var presentsOnAppear = false
    /// True while a snapshot test draws the entry. An entry that would focus a field on
    /// appearing (search, a keyboard toolbar) doesn't, because a keyboard can't be drawn into a
    /// snapshot and its window can't be closed under it.
    @Entry var isGallerySnapshot = false
}
