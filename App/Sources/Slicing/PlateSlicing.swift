// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ModelViewer

/// The Workspace's seam for slicing (forge docs/architecture.md "SlicerKit"). The app slices
/// with `EngineSlicer` (SlicerKit, any engine); tests and previews use `StandInSlicer`.
/// Nothing here names a slicer setting: printers, processes and filaments are profiles the
/// engine offers, chosen by their ids.
protocol PlateSlicing: Sendable {
    /// Shown wherever a result appears ("1 h 52 m · 18 g · OrcaSlicer 2.5.3").
    var name: String { get }
    var version: String { get }
    /// Whether this is a placeholder whose numbers mean nothing (the stand-in).
    var isStandIn: Bool { get }
    /// Why the slicer can't be used on this device, or nil when it can.
    var unavailableReason: String? { get }
    /// The engine's printers, processes and filaments.
    func profiles() async throws -> SlicerProfiles
    /// What a process sets for the common settings, with these printer and filament.
    func processValues(for selection: ProfileSelection) async throws -> CommonSettings
    func slice(_ request: SliceRequest) -> AsyncThrowingStream<SliceEvent, Error>
}

/// One profile as the inspector lists it.
struct ProfileChoice: Sendable, Hashable, Identifiable {
    var id: String
    var name: String
    var vendor: String?
    /// For printers: the model, for matching a saved printer ("Ender-3 Pro").
    var model: String?
    var nozzleDiameter: Double?
    /// For printers: the bed and height it prints on; nil when the slicer doesn't say.
    var machine: MachineDefinition?

    init(id: String, name: String, vendor: String? = nil, model: String? = nil, nozzleDiameter: Double? = nil,
         machine: MachineDefinition? = nil) {
        self.id = id
        self.name = name
        self.vendor = vendor
        self.model = model
        self.nozzleDiameter = nozzleDiameter
        self.machine = machine
    }
}

/// An engine's catalog: printers, and the processes and filaments meant for each.
struct SlicerProfiles: Sendable, Equatable {
    var printers: [ProfileChoice]
    var processesByPrinter: [String: [ProfileChoice]]
    var filamentsByPrinter: [String: [ProfileChoice]]

    static let empty = SlicerProfiles(printers: [], processesByPrinter: [:], filamentsByPrinter: [:])

    func processes(for printer: String) -> [ProfileChoice] { processesByPrinter[printer] ?? [] }
    func filaments(for printer: String) -> [ProfileChoice] { filamentsByPrinter[printer] ?? [] }
    func printer(_ id: String) -> ProfileChoice? { printers.first { $0.id == id } }
}

/// The three profiles a slice uses, by id.
struct ProfileSelection: Sendable, Hashable, Codable {
    var printer: String
    var process: String
    var filament: String
}

/// The person's changes to the process, in SlicerKit's portable common settings; nil keeps
/// the process profile's value.
struct CommonSettings: Sendable, Hashable, Codable {
    enum Supports: String, Sendable, Hashable, Codable, CaseIterable {
        case off, normal, tree
    }

    /// Millimeters.
    var layerHeight: Double?
    /// Percent, 0–100.
    var infillDensity: Double?
    var supports: Supports?

    var isEmpty: Bool { layerHeight == nil && infillDensity == nil && supports == nil }

    enum CodingKeys: String, CodingKey {
        case layerHeight = "layer_height", infillDensity = "infill_density", supports
    }
}

struct SliceRequest: Sendable {
    var plate: Plate
    var profiles: ProfileSelection
    var settings = CommonSettings()
    /// An empty folder the slicer writes `model.gcode` into.
    var outputFolder: URL
}

enum SliceEvent: Sendable {
    /// 0…1, and what's happening ("Generating infill"), in the user's language.
    case progress(Double, String)
    case finished(SliceResult)
}

/// What a slice produced, with where it came from (forge D-42: engine, version, profiles).
struct SliceResult: Sendable, Equatable {
    var duration: TimeInterval
    var filamentGrams: Double
    var filamentMeters: Double?
    var layers: Int
    var slicer: String
    var slicerVersion: String
    var warnings: [String]
    /// The G-code; nil for the stand-in, whose results can't be printed.
    var gcode: URL?
    var provenance: SliceProvenance?
    /// The common settings the slice used on top of its profiles.
    var settings = CommonSettings()
}

/// Which engine, SlicerKit and profiles made a slice: what `slice.json` records.
struct SliceProvenance: Sendable, Equatable, Codable {
    var engineID: String
    var engineName: String
    var engineVersion: String
    var engineRevision: Int
    var engineLicense: String
    var kitVersion: String
    var profiles: [Profile]
    /// SHA-256 of the resolved configuration the engine sliced with (profiles, common
    /// settings and overrides): equal hashes mean identical settings.
    var settingsHash: String?

    struct Profile: Sendable, Equatable, Codable {
        var kind: String
        var id: String
        var name: String
    }
}

/// A stand-in that pretends to slice: it walks through the stages and gives rough numbers
/// from the models' volume, for tests and previews. Its results say so, and have no G-code.
struct StandInSlicer: PlateSlicing {
    var name: String { String(localized: "Stand-in slicer") }
    var version: String { "0" }
    var isStandIn: Bool { true }
    var unavailableReason: String? { nil }
    /// Seconds per stage; tests set it to zero.
    var stageDelay: Duration = .milliseconds(350)

    static let catalog: SlicerProfiles = {
        let printer = ProfileChoice(id: "stand-in/ender-3-pro", name: "Ender-3 Pro 0.4 nozzle", vendor: "Creality",
                                    model: "Ender-3 Pro", nozzleDiameter: 0.4, machine: .ender3Pro)
        return SlicerProfiles(
            printers: [printer],
            processesByPrinter: [printer.id: ["0.12 mm Detail", "0.20 mm Standard", "0.28 mm Draft"].map {
                ProfileChoice(id: $0, name: $0)
            }],
            filamentsByPrinter: [printer.id: ["Generic PLA", "Generic PETG", "Generic TPU"].map {
                ProfileChoice(id: $0, name: $0)
            }])
    }()

    func profiles() async throws -> SlicerProfiles { Self.catalog }

    func processValues(for selection: ProfileSelection) async throws -> CommonSettings {
        CommonSettings(layerHeight: Double(selection.process.split(separator: " ").first ?? "0.2") ?? 0.2,
                       infillDensity: 15, supports: .off)
    }

    func slice(_ request: SliceRequest) -> AsyncThrowingStream<SliceEvent, Error> {
        let delay = stageDelay
        let name = self.name
        let version = self.version
        return AsyncThrowingStream { continuation in
            let task = Task {
                let stages = [
                    String(localized: "Preparing models"), String(localized: "Slicing layers"),
                    String(localized: "Generating supports"), String(localized: "Writing G-code"),
                ]
                for (i, stage) in stages.enumerated() {
                    continuation.yield(.progress(Double(i) / Double(stages.count), stage))
                    try await Task.sleep(for: delay)
                }
                continuation.yield(.finished(Self.estimate(request, slicer: name, version: version)))
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Rough numbers: about a third of the volume is extruded, PLA at 1.24 g/cm³, 12 mm³/s.
    static func estimate(_ request: SliceRequest, slicer: String, version: String) -> SliceResult {
        let volume = request.plate.objects.reduce(0) { $0 + $1.volume }
        let height = request.plate.objects.map { $0.worldBounds.max.z }.max() ?? 0
        let layerHeight = Double(request.profiles.process.split(separator: " ").first ?? "0.2") ?? 0.2
        let extruded = volume * 0.35
        return SliceResult(
            duration: extruded / 12 + height / layerHeight * 6,
            filamentGrams: extruded / 1000 * 1.24,
            layers: Int((height / layerHeight).rounded(.up)),
            slicer: slicer,
            slicerVersion: version,
            warnings: [String(localized: "Placeholder numbers from the stand-in slicer; nothing to print.")])
    }
}
