// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// Sample data the printer and library scenes add to the Gallery's: Library's captures, each
// model's description and files, and the printers the Add Printer sheet "finds". All made up
// and ours (rule 29); no real addresses, only made-up local host names.

extension Samples {
    /// Objects scanned with Object Capture, as Library keeps them.
    static let captures: [Model] = [
        Model(id: "capture-mug", name: "Mug scan", author: "Captured on iPhone", license: "Yours", material: "PLA", grams: 88,
              minutes: 240, systemImage: "mug.fill", color: .brown, added: "2026-12-14"),
        Model(id: "capture-knob", name: "Drawer knob", author: "Captured on iPhone", license: "Yours", material: "PETG", grams: 9,
              minutes: 28, systemImage: "circle.circle.fill", color: .mint, added: "2026-12-11"),
        Model(id: "capture-figure", name: "Clay figure", author: "Captured on iPad", license: "Yours", material: "PLA", grams: 35,
              minutes: 130, systemImage: "figure.stand", color: .orange, added: "2026-12-06"),
    ]

    /// The captures as the conditions have them: none, these three, or a dozen.
    static func captures(_ conditions: SampleConditions) -> [Model] {
        switch conditions.density {
        case .empty: []
        case .typical: captures
        case .busy:
            (0..<12).map { index in
                let capture = captures[index % captures.count]
                let round = index / captures.count
                guard round > 0 else { return capture }
                return Model(id: "\(capture.id)-\(round + 1)", name: "\(capture.name) \(round + 1)", author: capture.author,
                             license: capture.license, material: capture.material, grams: capture.grams, minutes: capture.minutes,
                             systemImage: capture.systemImage, color: capture.color, added: capture.added)
            }
        }
    }

    /// The model a print or a story is of, by name or id.
    static func model(named name: String) -> Model {
        (models + captures).first { $0.name == name || $0.id == name } ?? models[0]
    }

    /// The model each Discover story opens.
    static func model(for story: EditorialStory) -> Model {
        switch story.id {
        case "hinges": model(named: "hook")
        case "calibration": model(named: "tower")
        case "gridfinity": model(named: "bin")
        case "silk", "vase": model(named: "vase")
        default: models[0]
        }
    }

    /// A model's description, as its page shows it collapsed.
    static func description(of model: Model) -> String {
        """
        \(model.name) is a sample from the Gallery, drawn from its symbol. It prints without supports at 0.2 mm \
        layers in \(model.material), takes about \(model.grams) g of filament, and comes off the plate in one piece. \
        Print it with three walls and 15% gyroid infill; a brim helps on a cold bed. The first layers set the look, \
        so slow them to 20 mm/s. If the overhangs droop, turn the part-cooling fan up after the third layer. \
        Remixes are welcome under its license: keep the author's name with it.
        """
    }

    /// The files that come with a model: its project, its mesh, and its notes, with their sizes.
    static func files(of model: Model) -> [(name: String, kilobytes: Int, systemImage: String)] {
        let base = model.name.lowercased().replacingOccurrences(of: " ", with: "-")
        return [
            ("\(base).3mf", 820 + model.grams * 21, "shippingbox"),
            ("\(base).stl", 1_400 + model.grams * 37, "cube"),
            ("README.md", 4, "doc.text"),
        ]
    }

    /// A printer the Add Printer sheet finds on the network: its name, the connector that
    /// answered, its made-up local host name and its kind.
    struct FoundPrinter: Identifiable, Hashable, Sendable {
        let id: String
        let name: String
        let model: String
        let connector: String
        let host: String
    }

    static let foundPrinters: [FoundPrinter] = [
        FoundPrinter(id: "trident", name: "Voron Trident", model: "Voron Trident 300", connector: "Moonraker", host: "trident.local"),
        FoundPrinter(id: "mk3", name: "Prusa MK3S+", model: "Prusa i3 MK3S+", connector: "OctoPrint", host: "octopi.local"),
        FoundPrinter(id: "k1", name: "Creality K1", model: "Creality K1", connector: "Moonraker", host: "k1-max.local"),
        FoundPrinter(id: "sv06", name: "Sovol SV06", model: "Sovol SV06", connector: "OctoPrint", host: "sv06.local"),
    ]
}

/// Something Library keeps: a model, a print or a capture.
struct LibraryItem: Identifiable, Hashable, Sendable {
    enum Kind: String, CaseIterable, Hashable, Sendable {
        case all, models, prints, captures

        var title: String {
            switch self {
            case .all: "All"
            case .models: "Models"
            case .prints: "Prints"
            case .captures: "Captures"
            }
        }

        var systemImage: String {
            switch self {
            case .all: "square.grid.2x2"
            case .models: "cube"
            case .prints: "printer"
            case .captures: "camera.viewfinder"
            }
        }
    }

    let id: String
    let kind: Kind
    let model: Samples.Model
    let print: Samples.Print?

    var added: String { print?.date ?? model.added }
    var minutes: Int { print?.minutes ?? model.minutes }
}

extension EntryContext {
    /// Library's items, sized for the conditions: the models, the print history and the captures.
    var libraryItems: [LibraryItem] {
        models.map { LibraryItem(id: $0.id, kind: .models, model: $0, print: nil) }
            + prints.map { LibraryItem(id: $0.id, kind: .prints, model: Samples.model(named: $0.model), print: $0) }
            + Samples.captures(conditions).map { LibraryItem(id: $0.id, kind: .captures, model: $0, print: nil) }
    }

    /// A temperature as a metric chip's value and unit: "215" and "°C", in Tune's unit and region.
    func sceneDegrees(_ celsius: Double) -> (number: Double, digits: String, unit: String) {
        RowsAndStatusFormat.degrees(celsius, self)
    }

    /// "1 hr, 12 min", in Tune's region.
    func sceneDuration(minutes: Int) -> String { RowsAndStatusFormat.duration(seconds: minutes * 60, self) }

    /// "42%", in Tune's region.
    func scenePercent(_ fraction: Double) -> String { RowsAndStatusFormat.percent(fraction, self) }
}
