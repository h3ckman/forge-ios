// SPDX-License-Identifier: AGPL-3.0-only
import CryptoKit
import Foundation
import ModelViewer
import SlicerKit

/// Slices the Workspace's plate with a SlicerKit engine on the device. Engine-neutral: it
/// sees `any SlicingEngine`; `SlicerEngines` is the one place that names an engine.
///
/// The plate goes to the engine as one binary STL of every object where it sits; the engine
/// keeps the objects' relative placement and centers them on its bed.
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
        let library = try await library.value()
        var processes: [String: [ProfileChoice]] = [:]
        var filaments: [String: [ProfileChoice]] = [:]
        for printer in library.printers {
            processes[printer.id] = library.processes(for: printer).map { ProfileChoice(id: $0.id, name: $0.name, vendor: $0.vendor) }
            filaments[printer.id] = library.filaments(for: printer).map { ProfileChoice(id: $0.id, name: $0.name, vendor: $0.vendor) }
        }
        return SlicerProfiles(
            printers: library.printers.map {
                ProfileChoice(id: $0.id, name: $0.name, vendor: $0.vendor, model: $0.model, nozzleDiameter: $0.nozzleDiameter)
            },
            processesByPrinter: processes, filamentsByPrinter: filaments)
    }

    func slice(_ request: SliceRequest) -> AsyncThrowingStream<SliceEvent, Error> {
        let engine = self.engine
        let library = self.library
        return AsyncThrowingStream { continuation in
            let holder = SessionHolder()
            let task = Task.detached(priority: .userInitiated) {
                do {
                    let catalog = try await library.value()
                    let printer = try catalog.printer(named: request.profiles.printer)
                    let process = try catalog.process(named: request.profiles.process, for: printer)
                    let filament = try catalog.filament(named: request.profiles.filament, for: printer)
                    let configuration = SlicingSession.Configuration(printer: printer, process: process, filament: filament)

                    continuation.yield(.progress(0, String(localized: "Preparing models")))
                    let fm = FileManager.default
                    try fm.createDirectory(at: request.outputFolder, withIntermediateDirectories: true)
                    let stl = request.outputFolder.appendingPathComponent("plate.stl")
                    try MeshExport.binarySTL(MeshExport.placedMesh(of: request.plate)).write(to: stl)
                    defer { try? fm.removeItem(at: stl) }
                    let objectName = request.plate.objects.count == 1
                        ? request.plate.objects[0].name : String(localized: "Plate")
                    let plate = SlicerKit.Plate(models: [.init(url: stl, name: objectName)])

                    try Task.checkCancellation()
                    let session = try SlicingSession(engine: engine, plate: plate, configuration: configuration)
                    holder.set(session)
                    let gcode = request.outputFolder.appendingPathComponent("model.gcode")
                    try session.process(requests: [.gcode(to: gcode)])
                    var stage = String(localized: "Slicing")
                    var file: GCodeFile?
                    loop: for try await output in session.outputs {
                        switch output {
                        case .requestProgressInfo(_, let info):
                            if let s = info.stage { stage = Self.describe(s) }
                        case .requestProgress(_, let fraction):
                            continuation.yield(.progress(fraction, stage))
                        case .requestComplete(_, .gcode(let result)):
                            file = result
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
                    let hash = try? Self.configurationHash(of: file.url)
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
                            configurationHash: hash))))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: Self.explain(error))
                }
            }
            continuation.onTermination = { _ in
                holder.cancel()
                task.cancel()
            }
        }
    }

    // MARK: Helpers

    /// The engine's stage in the user's language.
    static func describe(_ stage: SlicingSession.Stage) -> String {
        switch stage {
        case .prepare: String(localized: "Preparing models")
        case .slice: String(localized: "Slicing layers")
        case .perimeters: String(localized: "Generating walls")
        case .infill: String(localized: "Generating infill")
        case .supports: String(localized: "Generating supports")
        case .gcode: String(localized: "Writing G-code")
        default: String(localized: "Slicing")
        }
    }

    /// Errors with what the person can do about them.
    static func explain(_ error: any Error) -> any Error {
        if error is CancellationError { return error }
        if let error = error as? SlicingSession.Error, case .insufficientMemory = error {
            return SliceFailure.lowMemory
        }
        return error
    }

    /// SHA-256 of the settings block the engine writes at the end of its G-code (OrcaSlicer:
    /// between `; CONFIG_BLOCK_START` and `; CONFIG_BLOCK_END`), which holds the resolved
    /// printer, process and filament. Nil when the file has no such block.
    static func configurationHash(of gcode: URL) throws -> String? {
        let handle = try FileHandle(forReadingFrom: gcode)
        defer { try? handle.close() }
        let size = try handle.seekToEnd()
        let tail: UInt64 = 1 << 20
        try handle.seek(toOffset: size > tail ? size - tail : 0)
        guard let data = try handle.readToEnd(), let text = String(data: data, encoding: .utf8) else { return nil }
        guard let start = text.range(of: "; CONFIG_BLOCK_START"),
              let end = text.range(of: "; CONFIG_BLOCK_END", range: start.upperBound..<text.endIndex) else { return nil }
        let block = text[start.upperBound..<end.lowerBound]
        return SHA256.hash(data: Data(block.utf8)).map { String(format: "%02x", $0) }.joined()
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
