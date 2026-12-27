// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import Foundation
import ModelViewer
import SlicerKit
import simd

/// Slices the Workspace's plate with a SlicerKit engine on the device. Engine-neutral: it
/// sees `any SlicingEngine`; `SlicerEngines` is the one place that names an engine.
///
/// Each object goes to the engine as a mesh in memory with its transform, so the engine
/// prints the plate as arranged and labels every object (Klipper's exclude_object).
struct EngineSlicer: PlateSlicing {
    let engine: any SlicingEngine
    private let library: LibraryCache

    init(engine: any SlicingEngine) {
        self.engine = engine
        library = LibraryCache(engine: engine)
    }

    var name: String { engine.descriptor.name }
    var version: String { engine.descriptor.version }
    var isStandIn: Bool { false }

    var unavailableReason: String? {
        switch engine.availability {
        case .available: nil
        case .unavailable(let reason): String(localized: "\(name) can't run here (\(String(describing: reason))).")
        }
    }

    func profiles() async throws -> SlicerProfiles {
        let interval = Signposts.begin("profiles.load", .profiles)
        defer { interval.end() }
        let library = try await library.value()
        var processes: [String: [ProfileChoice]] = [:]
        var filaments: [String: [ProfileChoice]] = [:]
        for printer in library.printers {
            processes[printer.id] = library.processes(for: printer).map { ProfileChoice(id: $0.id, name: $0.name, vendor: $0.vendor) }
            filaments[printer.id] = library.filaments(for: printer).map { ProfileChoice(id: $0.id, name: $0.name, vendor: $0.vendor) }
        }
        return SlicerProfiles(
            printers: library.printers.map {
                ProfileChoice(id: $0.id, name: $0.name, vendor: $0.vendor, model: $0.model, nozzleDiameter: $0.nozzleDiameter,
                              machine: ModelViewer.MachineDefinition($0))
            },
            processesByPrinter: processes, filamentsByPrinter: filaments)
    }

    /// Asks the engine for the configuration it would slice with (a 10 mm cube stands in for
    /// the plate; nothing is sliced) and reads the common settings back through its schema.
    func processValues(for selection: ProfileSelection) async throws -> CommonSettings {
        let catalog = try await library.value()
        let schema = try await engine.settingsSchema
        let printer = try catalog.printer(named: selection.printer)
        let configuration = SlicingSession.Configuration(
            printer: printer, process: try catalog.process(named: selection.process, for: printer),
            filament: try catalog.filament(named: selection.filament, for: printer))
        let cube = ModelViewer.TriangleMesh.box(size: [10, 10, 10])
        let plate = SlicerKit.Plate(models: [.init(mesh: .init(vertices: cube.positions, indices: cube.indices),
                                                   name: "probe", transform: SlicerKit.Plate.Transform(matrix_identity_float4x4))])
        let session = try SlicingSession(engine: engine, plate: plate, configuration: configuration)
        try session.process(requests: [.resolvedSettings])
        for try await output in session.outputs {
            switch output {
            case .requestComplete(_, .resolvedSettings(let resolved)):
                return Self.common(from: resolved.values, schema: schema)
            case .requestError(_, let error):
                throw error
            case .processingComplete, .processingCancelled:
                throw CancellationError()
            default:
                continue
            }
        }
        throw CancellationError()
    }

    func slice(_ request: SliceRequest) -> AsyncThrowingStream<SliceEvent, Error> {
        let engine = self.engine
        let library = self.library
        return AsyncThrowingStream { continuation in
            let holder = SessionHolder()
            let task = Task.detached(priority: .userInitiated) {
                let interval = Signposts.begin("slice.run", .slicing)
                defer { interval.end() }
                do {
                    let catalog = try await library.value()
                    let printer = try catalog.printer(named: request.profiles.printer)
                    let process = try catalog.process(named: request.profiles.process, for: printer)
                    let filament = try catalog.filament(named: request.profiles.filament, for: printer)
                    var configuration = SlicingSession.Configuration(printer: printer, process: process, filament: filament)
                    configuration.common = Self.common(request.settings)

                    continuation.yield(.progress(0, String(localized: "Preparing models")))
                    try FileManager.default.createDirectory(at: request.outputFolder, withIntermediateDirectories: true)
                    let plate = Self.plate(request.plate)

                    try Task.checkCancellation()
                    let session = try SlicingSession(engine: engine, plate: plate, configuration: configuration)
                    holder.set(session)
                    continuation.yield(.progress(0, String(localized: "Checking memory")))
                    let estimate = try await session.estimate()
                    guard estimate.fitsInMemory else {
                        throw SlicingSession.Error.insufficientMemory(estimated: estimate.peakMemory,
                                                                      available: estimate.availableMemory ?? 0)
                    }
                    try Task.checkCancellation()
                    let gcode = request.outputFolder.appendingPathComponent("model.gcode")
                    try session.process(requests: [.gcode(to: gcode)])
                    var stage = String(localized: "Slicing")
                    var file: GCodeFile?
                    loop: for try await output in session.outputs {
                        switch output {
                        case .requestProgressInfo(_, let info):
                            if let s = info.stage { stage = s.localizedName }
                        case .requestProgress(_, let fraction):
                            continuation.yield(.progress(fraction, stage))
                        case .requestComplete(_, .gcode(let result)):
                            file = result
                        case .requestComplete:
                            continue
                        case .requestError(_, let error):
                            throw error
                        case .warning:
                            continue
                        case .processingCancelled:
                            throw CancellationError()
                        case .processingComplete:
                            break loop
                        }
                    }
                    guard let file else { throw SlicingSession.Error.engine(message: String(localized: "The slicer finished without G-code.")) }
                    continuation.yield(.progress(1, String(localized: "Reading the result")))
                    continuation.yield(.finished(SliceResult(
                        duration: file.estimate.duration.seconds,
                        filamentGrams: file.estimate.filamentGrams,
                        filamentMeters: file.estimate.filamentMillimeters / 1000,
                        layers: file.layerCount,
                        slicer: file.engine.name,
                        slicerVersion: file.engine.version,
                        warnings: file.warnings.map(\.message),
                        gcode: file.url,
                        provenance: SliceProvenance(
                            engineID: file.engine.id, engineName: file.engine.name, engineVersion: file.engine.version,
                            engineRevision: file.engine.revision, engineLicense: file.engine.license,
                            kitVersion: file.kitVersion,
                            profiles: [
                                .init(kind: "printer", id: printer.id, name: printer.name),
                                .init(kind: "process", id: process.id, name: process.name),
                                .init(kind: "filament", id: filament.id, name: filament.name),
                            ],
                            settingsHash: file.settingsHash),
                        settings: request.settings)))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in
                holder.cancel()
                task.cancel()
            }
        }
    }

    // MARK: Helpers

    /// The Workspace's objects as SlicerKit models: each mesh as imported (centered on its
    /// own bounds), moved by its transform made relative to the bed's center, which is
    /// where SlicerKit places a model with no translation (`PrinterProfile.bedCenter`).
    static func plate(_ plate: ModelViewer.Plate) -> SlicerKit.Plate {
        let center = plate.machine.bedCenter
        let toBed = simd_double4x4(columns: ([1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [-center.x, -center.y, 0, 1]))
        return SlicerKit.Plate(models: plate.objects.map { object in
            let m = toBed * object.transform.matrix
            let matrix = simd_float4x4(columns: (SIMD4<Float>(m.columns.0), SIMD4<Float>(m.columns.1),
                                                 SIMD4<Float>(m.columns.2), SIMD4<Float>(m.columns.3)))
            return SlicerKit.Plate.Model(
                mesh: .init(vertices: object.mesh.positions, indices: object.mesh.indices),
                name: object.name, transform: SlicerKit.Plate.Transform(matrix))
        })
    }

    /// The person's changes to the process, as SlicerKit's common settings.
    static func common(_ settings: CommonSettings) -> [CommonSetting: SettingValue] {
        var common: [CommonSetting: SettingValue] = [:]
        if let h = settings.layerHeight { common[.layerHeight] = .millimeters(h) }
        if let d = settings.infillDensity { common[.infillDensity] = .percent(d) }
        if let s = settings.supports { common[.supports] = .choice(s.rawValue) }
        return common
    }
}

extension EngineSlicer {
    /// The common settings in an engine's resolved configuration, found through the keys its
    /// schema maps them to. A supports switch that's off means off; otherwise the style's
    /// option says which common choice it is.
    static func common(from values: [SettingKey: String], schema: SettingsSchema) -> CommonSettings {
        func number(_ common: CommonSetting) -> Double? {
            for setting in schema.settings(for: common) {
                guard var text = values[setting.key] else { continue }
                if text.hasSuffix("%") { text.removeLast() }
                if let value = Double(text) { return value }
            }
            return nil
        }
        var settings = CommonSettings(layerHeight: number(.layerHeight), infillDensity: number(.infillDensity))
        let supports = schema.settings(for: .supports)
        if supports.contains(where: { $0.kind == .bool && values[$0.key] == "0" }) {
            settings.supports = .off
        } else if let style = supports.first(where: { $0.kind == .enumeration }), let value = values[style.key],
                  let common = style.options.first(where: { $0.value == value })?.common {
            settings.supports = CommonSettings.Supports(rawValue: common)
        } else if supports.contains(where: { $0.kind == .bool && values[$0.key] == "1" }) {
            settings.supports = .normal
        }
        return settings
    }
}

/// Why a slice stopped, with advice.
enum SliceFailure: LocalizedError, Equatable {
    /// iOS asked the app to free memory while slicing, or there wasn't enough to start.
    case lowMemory

    var errorDescription: String? {
        switch self {
        case .lowMemory: String(localized: "There isn't enough memory to slice this plate.")
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .lowMemory:
            String(localized: "Close other apps and try again, or slice fewer or simpler models, or a coarser process.")
        }
    }
}

/// The engine's bundled profiles, read once per slicer.
private actor LibraryCache {
    let engine: any SlicingEngine
    private var library: ProfileLibrary?

    init(engine: any SlicingEngine) { self.engine = engine }

    func value() async throws -> ProfileLibrary {
        if let library { return library }
        let loaded = try await engine.bundledProfiles
        library = loaded
        return loaded
    }
}

/// The running session, so cancelling the stream cancels the engine at once.
private final class SessionHolder: @unchecked Sendable {
    private let lock = NSLock()
    private var session: SlicingSession?
    private var cancelled = false

    func set(_ session: SlicingSession) {
        lock.lock()
        self.session = session
        let cancelled = self.cancelled
        lock.unlock()
        if cancelled { session.cancel() }
    }

    func cancel() {
        lock.lock()
        cancelled = true
        let session = self.session
        lock.unlock()
        session?.cancel()
    }
}

private extension Duration {
    var seconds: TimeInterval {
        let (s, attoseconds) = components
        return TimeInterval(s) + TimeInterval(attoseconds) / 1e18
    }
}
