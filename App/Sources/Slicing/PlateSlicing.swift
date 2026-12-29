// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ModelViewer

/// The Workspace's seam for slicing (forge docs/architecture.md "SlicerKit"). The app slices
/// with `EngineSlicer` (SlicerKit, any engine); tests and previews use `StandInSlicer`.
/// Nothing here names a slicer setting: printers, processes and filaments are profiles the
/// engine offers, chosen by their ids.
protocol PlateSlicing: Sendable {
    /// Tells the slicers apart, in a kept plate too.
    var id: String { get }
    /// Shown wherever a result appears ("1 h 52 m · 18 g · OrcaSlicer 2.5.3").
    var name: String { get }
    var version: String { get }
    /// Whether the slicer is a beta; its name then says so.
    var isPrerelease: Bool { get }
    /// Whether this is a placeholder whose numbers mean nothing (the stand-in).
    var isStandIn: Bool { get }
    /// Why the slicer can't be used on this device, or nil when it can.
    var unavailableReason: String? { get }
    /// The engine's printers, processes and filaments.
    func profiles() async throws -> SlicerProfiles
    /// What a process sets for the common settings, with these printer and filament.
    func processValues(for selection: ProfileSelection) async throws -> CommonSettings
    /// Throws a `MemoryWarning` before it starts when the estimate is over what the app can use.
    func slice(_ request: SliceRequest) -> AsyncThrowingStream<SliceEvent, Error>
}

extension PlateSlicing {
    /// The name people choose it by.
    var title: String {
        guard isPrerelease else { return name }
        return String(localized: "\(name) Beta", table: "Plate", comment: "Plate: a slicer that's still a beta; its name")
    }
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
    /// For filaments: what it's made of ("PETG"); nil when the slicer doesn't say.
    var material: String?

    init(id: String, name: String, vendor: String? = nil, model: String? = nil, nozzleDiameter: Double? = nil,
         machine: MachineDefinition? = nil, material: String? = nil) {
        self.id = id
        self.name = name
        self.vendor = vendor
        self.model = model
        self.nozzleDiameter = nozzleDiameter
        self.machine = machine
        self.material = material
    }

    /// The name without what a slicer puts after "@", the printers that it's for.
    var shortName: String { Self.shortName(name) }

    static func shortName(_ name: String) -> String {
        guard let at = name.firstIndex(of: "@") else { return name }
        let short = name[..<at].trimmingCharacters(in: .whitespaces)
        return short.isEmpty ? name : short
    }
}

/// The three profiles a slice uses, by id.
struct ProfileSelection: Sendable, Hashable, Codable {
    var printer: String
    var process: String
    var filament: String
}

/// The three profiles while they're being chosen: one that's nil waits for the person.
struct ProfilePicks: Sendable, Hashable, Codable {
    var printer: String?
    var process: String?
    var filament: String?

    init(printer: String? = nil, process: String? = nil, filament: String? = nil) {
        self.printer = printer
        self.process = process
        self.filament = filament
    }

    /// What to slice with, once all three are chosen.
    var selection: ProfileSelection? {
        guard let printer, let process, let filament else { return nil }
        return ProfileSelection(printer: printer, process: process, filament: filament)
    }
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
    /// Slice although the memory estimate may be over what the app can use: the person said so.
    var ignoresMemoryEstimate = false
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
    /// What the filament is made of ("PETG"); nil when the slicer doesn't say.
    var material: String?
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
    var id = "stand-in"
    var name = String(localized: "Stand-in slicer")
    var version: String { "0" }
    var isPrerelease = false
    var isStandIn: Bool { true }
    var unavailableReason: String? { nil }
    /// Seconds per stage; tests set it to zero.
    var stageDelay: Duration = .milliseconds(350)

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
