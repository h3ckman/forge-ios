// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit
import ProjectStore

/// `slice.json`: which engine, SlicerKit and profiles made a slice, and what it estimated
/// (forge docs/data-layout.md, D-42; schema in `spec/slice.schema.json`).
struct SliceRecord: Codable, Equatable {
    static let currentVersion = 1
    static let fileName = "slice.json"

    var format = "forge.slice"
    var version = SliceRecord.currentVersion
    /// The plate's title when it was sliced, which names the G-code as it leaves the app; `nil` in
    /// an older record.
    var title: String?
    var created: Date
    var engine: Engine
    var slicerKit: SlicerKitInfo
    var profiles: [SliceProvenance.Profile]
    /// SHA-256 of the resolved configuration the engine sliced with (SlicerKit's
    /// `GCodeFile.settingsHash`).
    var settingsHash: String?
    /// SlicerKit common settings changed on top of the profiles.
    var common: CommonSettings
    var estimate: Estimate
    var warnings: [String]
    var printer: Printer?
    var gcode: String

    struct Engine: Codable, Equatable {
        var id: String
        var name: String
        var version: String
        var revision: Int
        var license: String
    }

    struct SlicerKitInfo: Codable, Equatable {
        var version: String
    }

    struct Estimate: Codable, Equatable {
        var durationSeconds: Double
        var filamentGrams: Double
        var filamentMeters: Double?
        var layers: Int
    }

    struct Printer: Codable, Equatable {
        var name: String
        var connector: String
        var model: String?
        var hardware: HardwareSnapshot
    }

    init?(result: SliceResult, title: String, printer: PrinterRecord?, created: Date = .now) {
        guard let p = result.provenance, let gcode = result.gcode else { return nil }
        self.title = title
        self.created = created
        engine = Engine(id: p.engineID, name: p.engineName, version: p.engineVersion, revision: p.engineRevision,
                        license: p.engineLicense)
        slicerKit = SlicerKitInfo(version: p.kitVersion)
        profiles = p.profiles
        settingsHash = p.settingsHash
        common = result.settings
        estimate = Estimate(durationSeconds: result.duration, filamentGrams: result.filamentGrams,
                            filamentMeters: result.filamentMeters, layers: result.layers)
        warnings = result.warnings
        self.printer = printer.map {
            Printer(name: $0.name, connector: $0.connection.connector.rawValue, model: $0.machine.model, hardware: $0.hardware)
        }
        self.gcode = gcode.lastPathComponent
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    /// The slice folder's name: when (UTC), engine and version, process, filament
    /// ("2026-12-10T1530_orcaslicer-2.5.3_0.20-standard_generic-pla").
    static func folderName(created: Date, provenance: SliceProvenance) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd'T'HHmm"
        let time = formatter.string(from: created)
        func slug(_ kind: String) -> String {
            let name = provenance.profiles.first { $0.kind == kind }?.name ?? kind
            let short = name.split(separator: "@").first.map(String.init) ?? name
            let words = short.lowercased().replacingOccurrences(of: "mm", with: "")
                .split { !$0.isLetter && !$0.isNumber && $0 != "." && $0 != "+" }
            return words.joined(separator: "-")
        }
        return "\(time)_\(provenance.engineID)-\(provenance.engineVersion)_\(slug("process"))_\(slug("filament"))"
    }
}

/// `hardware.md`: the printer as it was for this slice, for people reading the folder.
enum HardwareNote {
    static func markdown(for record: PrinterRecord?) -> String {
        guard let record else {
            return "# Hardware\n\nNo printer was set up when this was sliced.\n"
        }
        var lines = ["# Hardware", "", "- Printer: \(record.name)", "- Connection: \(record.connection.connector.rawValue)"]
        if let model = record.machine.model { lines.append("- Model: \(model)") }
        if let flavor = record.machine.gcodeFlavor { lines.append("- Firmware: \(flavor)") }
        if let profile = record.machine.profile { lines.append("- Slicer printer profile: \(profile)") }
        for (slicer, profile) in (record.machine.otherProfiles ?? [:]).sorted(by: { $0.key < $1.key }) {
            lines.append("- Printer profile for \(slicer): \(profile)")
        }
        let h = record.hardware
        if let d = h.nozzleDiameter { lines.append("- Nozzle: \(d.formatted()) mm\(h.nozzleMaterial.map { " \($0)" } ?? "")") }
        if let material = h.loadedMaterial { lines.append("- Material: \(material)") }
        if let plate = h.buildPlate { lines.append("- Build plate: \(plate)") }
        if let updated = h.updated { lines.append("- Hardware last confirmed: \(updated.formatted(.iso8601))") }
        return lines.joined(separator: "\n") + "\n"
    }
}

/// Where a Workspace saves its slices: the iteration folder of the model it opened
/// (forge D-12: `<iteration>/slices/<when>_<engine>…/`).
struct SliceDestination: Sendable, Hashable {
    /// Posted once a slice is saved into a project; the object is its folder.
    static let didSave = Notification.Name("SliceDestination.didSave")

    var location: ProjectLocation
    var folder: URL

    /// The iteration folder for a model file: its own folder, or the one above a part
    /// folder such as `stl/` or `files/`.
    init(location: ProjectLocation, modelFile: URL) {
        self.location = location
        var folder = modelFile.deletingLastPathComponent()
        let parts: Set<String> = ["stl", "stls", "3mf", "obj", "step", "files", "file", "parts", "models", "model", "source"]
        if parts.contains(folder.lastPathComponent.lowercased()) { folder.deleteLastPathComponent() }
        self.folder = folder
    }

    /// Copies a finished slice folder into `<folder>/slices/<name>/` in one coordinated
    /// write. Never replaces anything: a taken name gets " 2", " 3", …
    func save(_ staged: URL, named name: String) async throws -> URL {
        let location = self.location
        let slices = folder.appendingPathComponent("slices", isDirectory: true)
        let saved = try await Task.detached(priority: .userInitiated) {
            try FolderAccess.withAccess(to: location) {
                let fm = FileManager.default
                try fm.createDirectory(at: slices, withIntermediateDirectories: true)
                var candidate = name
                var n = 2
                while fm.fileExists(atPath: slices.appendingPathComponent(candidate).path) {
                    candidate = "\(name) \(n)"
                    n += 1
                }
                let destination = slices.appendingPathComponent(candidate, isDirectory: true)
                var coordinationError: NSError?
                var copyError: (any Error)?
                NSFileCoordinator().coordinate(writingItemAt: destination, options: [], error: &coordinationError) { url in
                    do { try fm.copyItem(at: staged, to: url) } catch { copyError = error }
                }
                if let coordinationError { throw coordinationError }
                if let copyError { throw copyError }
                return destination
            }
        }.value
        NotificationCenter.default.post(name: Self.didSave, object: saved)
        return saved
    }
}

/// The app's own folder for slices in progress and slices with no project
/// (Caches, so the system may clear old ones).
enum SliceStaging {
    static var root: URL { URL.cachesDirectory.appendingPathComponent("Slices", isDirectory: true) }

    static func newFolder() -> URL {
        root.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    /// Writes `slice.json` and `hardware.md` beside the G-code.
    static func writeRecord(_ record: SliceRecord, printer: PrinterRecord?, in folder: URL) throws {
        try record.encoded().write(to: folder.appendingPathComponent(SliceRecord.fileName), options: .atomic)
        try Data(HardwareNote.markdown(for: printer).utf8).write(to: folder.appendingPathComponent("hardware.md"), options: .atomic)
    }
}
