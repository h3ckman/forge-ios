// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit
@testable import Forge

/// A printer whose state changes only when a test says so, with no camera (a camera would load a
/// picture over the network).
actor TestPrinter: PrinterConnection, FileUploading, JobControlling, EmergencyStopping {
    let identity = PrinterIdentity(connector: ConnectorID("test"), printerModel: "Ender-3 Pro", firmware: "Klipper v0.12")
    let capabilities: Set<PrinterCapability> = [.fileUploading, .jobControlling, .emergencyStopping]
    private(set) var connectionState: ConnectionState = .disconnected
    private(set) var currentSnapshot: PrinterSnapshot
    private var snapshotStreams: [AsyncStream<PrinterSnapshot>.Continuation] = []
    private(set) var uploaded: [String] = []
    /// The bytes of each upload, in the order of `uploaded`.
    private(set) var contents: [Data] = []
    private(set) var started: [String] = []
    private(set) var stops = 0
    private var startError: PrinterError?
    private var holdsUploads = false
    private var heldUploads: [CheckedContinuation<Void, Never>] = []

    init(snapshot: PrinterSnapshot, startError: PrinterError? = nil) {
        currentSnapshot = snapshot
        self.startError = startError
    }

    func connect() async throws { connectionState = .connected }
    func disconnect() async { connectionState = .disconnected }
    func snapshots() async -> AsyncStream<PrinterSnapshot> {
        let (stream, continuation) = AsyncStream.makeStream(of: PrinterSnapshot.self)
        continuation.yield(currentSnapshot)
        snapshotStreams.append(continuation)
        return stream
    }
    /// The printer's state changes, as when someone starts a print from its own screen.
    func report(_ snapshot: PrinterSnapshot) {
        currentSnapshot = snapshot
        snapshotStreams.forEach { $0.yield(snapshot) }
    }
    /// Uploads wait, as over a slow network, until `letUploadsGo()`.
    func holdUploads() { holdsUploads = true }
    func letUploadsGo() {
        holdsUploads = false
        heldUploads.forEach { $0.resume() }
        heldUploads = []
    }
    func events() async -> AsyncStream<PrinterEvent> { AsyncStream { _ in } }
    func files() async throws -> [RemoteFile] { [] }
    func upload(_ data: Data, filename: String, options: UploadOptions) async throws -> UploadResult {
        uploaded.append(filename)
        contents.append(data)
        if holdsUploads { await withCheckedContinuation { heldUploads.append($0) } }
        return UploadResult(file: RemoteFile(path: filename))
    }
    func deleteFile(_ path: String) async throws {}
    func startPrint(_ path: String) async throws {
        if let startError { throw startError }
        started.append(path)
    }
    func pausePrint() async throws {}
    func resumePrint() async throws {}
    func cancelPrint() async throws {}
    func emergencyStop() async throws { stops += 1 }
}

extension PrinterSnapshot {
    static let idleCold = PrinterSnapshot(
        firmware: .ready,
        heaters: [
            Heater(id: "extruder", role: .nozzle(0), name: "extruder", actual: 22, target: 0),
            Heater(id: "heater_bed", role: .bed, name: "heater_bed", actual: 21, target: 0),
        ],
        job: PrintJob(state: .idle)
    )
    static let printingWarm = PrinterSnapshot(
        firmware: .ready,
        heaters: [
            Heater(id: "extruder", role: .nozzle(0), name: "extruder", actual: 209, target: 210),
            Heater(id: "heater_bed", role: .bed, name: "heater_bed", actual: 60, target: 60),
        ],
        job: PrintJob(state: .printing, file: "other.gcode")
    )
}
