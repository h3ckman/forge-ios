// SPDX-License-Identifier: MPL-2.0
import Foundation

/// One thing a connection can do. Each case has a protocol of the same name that a
/// connector adopts only where it's real (forge D-39). `PrinterConnection.capabilities`
/// says which of them work right now.
public enum PrinterCapability: String, Sendable, Hashable, CaseIterable, Codable {
    case fileUploading
    case jobControlling
    /// Immediate stops only: a queued `M112` never qualifies.
    case emergencyStopping
    case temperatureControlling
    case motionControlling
    case gcodeConsole
    case macroRunning
    case webcams
    case excludingObjects
    case materialSystem
    case jobHistory
    case logReading

    /// Whether `connection` adopts this capability's protocol.
    public func isAdopted(by connection: any PrinterConnection) -> Bool {
        switch self {
        case .fileUploading: connection is any FileUploading
        case .jobControlling: connection is any JobControlling
        case .emergencyStopping: connection is any EmergencyStopping
        case .temperatureControlling: connection is any TemperatureControlling
        case .motionControlling: connection is any MotionControlling
        case .gcodeConsole: connection is any GCodeConsole
        case .macroRunning: connection is any MacroRunning
        case .webcams: connection is any Webcams
        case .excludingObjects: connection is any ExcludingObjects
        case .materialSystem: connection is any MaterialSystem
        case .jobHistory: connection is any JobHistory
        case .logReading: connection is any LogReading
        }
    }

    /// Every capability whose protocol `connection` adopts (what it can ever do).
    public static func adopted(by connection: any PrinterConnection) -> Set<PrinterCapability> {
        Set(allCases.filter { $0.isAdopted(by: connection) })
    }
}

// MARK: - Capability protocols

/// Puts files on the printer (or wherever the connector sends them: a folder, an
/// SD card) and lists what's there.
public protocol FileUploading: PrinterConnection {
    /// Printable files, newest first where the host says when they changed.
    func files() async throws -> [RemoteFile]
    /// Sends a file. With `options.startPrint` the print starts once it lands, where
    /// the connector can do that (`JobControlling`): run the preflight first (D-17).
    func upload(_ data: Data, filename: String, options: UploadOptions) async throws -> UploadResult
    /// Removes a file the connector itself listed. Never call it for the person's
    /// own files without asking them (D-12).
    func deleteFile(_ path: String) async throws
}

extension FileUploading {
    /// Uploads without starting a print.
    public func upload(_ data: Data, filename: String) async throws -> UploadResult {
        try await upload(data, filename: filename, options: UploadOptions())
    }

    /// Reads a file and uploads it under its own name.
    public func upload(fileAt url: URL, options: UploadOptions = UploadOptions()) async throws -> UploadResult {
        // Reads the whole file into memory: connectors take `Data`.
        let data = try Data(contentsOf: url)
        return try await upload(data, filename: url.lastPathComponent, options: options)
    }
}

/// Starts, pauses, resumes and cancels jobs. Starting is the caller's to guard (D-17).
public protocol JobControlling: PrinterConnection {
    /// Starts printing a file already on the printer (a path from `files()`).
    func startPrint(_ path: String) async throws
    func pausePrint() async throws
    func resumePrint() async throws
    func cancelPrint() async throws
}

/// Halts the printer at once. Adopt this only when the stop bypasses every command
/// queue (Moonraker's `printer.emergency_stop`); a connector whose only stop is a
/// queued `M112` must not, because the printer would finish what's queued first.
public protocol EmergencyStopping: PrinterConnection {
    func emergencyStop() async throws
}

/// Sets heater targets, addressed by the snapshot's heater ids.
public protocol TemperatureControlling: PrinterConnection {
    /// Sets a heater's target in °C; 0 turns it off.
    func setTargetTemperature(_ celsius: Double, for heater: Heater.ID) async throws
}

/// Moves the printer. Every call is an explicit action by the person.
public protocol MotionControlling: PrinterConnection {
    /// Homes the given axes; an empty set homes all of them.
    func home(_ axes: Set<Axis>) async throws
    /// Moves one axis by `distance` mm, relative to where it is, at `speed` mm/s.
    func jog(_ axis: Axis, by distance: Double, speed: Double?) async throws
    /// Turns the steppers off.
    func disableMotors() async throws
    /// Extrudes `length` mm (negative retracts) at `speed` mm/s. Refuses when the
    /// nozzle is known to be cold.
    func extrude(_ length: Double, speed: Double?) async throws
}

/// Sends raw G-code; replies arrive as `.console` events.
public protocol GCodeConsole: PrinterConnection {
    /// Sends G-code (lines separated by `\n`). On hosts that run it synchronously
    /// (Moonraker), this returns when the firmware has finished it.
    func sendGCode(_ script: String) async throws
}

/// Named macros, plus the host's recovery actions (a firmware restart after a halt).
public protocol MacroRunning: PrinterConnection {
    func macros() async throws -> [Macro]
    func runMacro(_ name: String, parameters: [String: String]) async throws
    /// The recovery actions this host offers right now.
    var recoveryActions: [RecoveryAction] { get async }
    func perform(_ action: RecoveryAction) async throws
}

/// The printer's cameras.
public protocol Webcams: PrinterConnection {
    func webcams() async throws -> [Webcam]
}

/// Skips objects of the running print. The objects are in the snapshot's `printObjects`.
public protocol ExcludingObjects: PrinterConnection {
    func excludeObject(_ name: String) async throws
}

/// A multi-material unit (AMS, CFS, MMU). The slots are in the snapshot's `materialSlots`.
public protocol MaterialSystem: PrinterConnection {
    func loadMaterial(from slot: MaterialSlot.ID) async throws
    func unloadMaterial() async throws
}

/// Past jobs, as the host records them.
public protocol JobHistory: PrinterConnection {
    /// The newest `limit` jobs, newest first.
    func history(limit: Int) async throws -> [JobRecord]
}

/// The host's own logs (Klipper's and Moonraker's), read only. What the printer doctor
/// reads (forge D-50); it never changes the printer.
public protocol LogReading: PrinterConnection {
    /// The log files the host keeps, current and rotated.
    func logFiles() async throws -> [RemoteFile]
    /// A log file's text: the last `lastBytes` of it, or all of it when `nil`.
    func readLog(_ path: String, lastBytes: Int?) async throws -> LogText
    /// The bytes `bytes` of a log file (clamped to its end), for reading further back than
    /// a tail did.
    func readLog(_ path: String, bytes: Range<Int>) async throws -> LogText
    /// Where a browser can open the whole file, when the host serves it.
    nonisolated func logURL(_ path: String) -> URL?
}

extension LogReading {
    /// For a host that can't send part of a file: reads it all and keeps `bytes`.
    public func readLog(_ path: String, bytes: Range<Int>) async throws -> LogText {
        let whole = try await readLog(path, lastBytes: nil)
        let data = Data(whole.text.utf8)
        let lower = min(max(0, bytes.lowerBound), data.count), upper = min(max(lower, bytes.upperBound), data.count)
        return LogText(path: path, text: String(decoding: data[lower..<upper], as: UTF8.self), totalBytes: data.count,
                       isTail: upper == data.count && lower > 0, offset: lower)
    }

    public nonisolated func logURL(_ path: String) -> URL? { nil }
}

// MARK: - Supporting types

/// A log file, or the end of one.
public struct LogText: Sendable, Equatable {
    /// The file's path, as `logFiles()` lists it.
    public var path: String
    public var text: String
    /// The file's size in bytes, where the host says.
    public var totalBytes: Int?
    /// Only the end of the file was read: the first line may be cut.
    public var isTail: Bool
    /// Where `text` starts in the file, in bytes, where it's known.
    public var offset: Int?

    public init(path: String, text: String, totalBytes: Int? = nil, isTail: Bool = false, offset: Int? = nil) {
        self.path = path
        self.text = text
        self.totalBytes = totalBytes
        self.isTail = isTail
        self.offset = offset ?? (isTail ? totalBytes.map { $0 - text.utf8.count } : 0)
    }
}

/// A G-code macro the printer defines.
public struct Macro: Sendable, Equatable, Identifiable {
    public var name: String
    public var description: String?
    public var id: String { name }

    public init(name: String, description: String? = nil) {
        self.name = name
        self.description = description
    }
}

/// A way to get a halted or stuck printer going again. The app names these in its
/// own strings.
public enum RecoveryAction: String, Sendable, Hashable, CaseIterable {
    /// Restart the firmware (Klipper's `FIRMWARE_RESTART`): needed after an
    /// emergency stop or a shutdown.
    case firmwareRestart
    /// Restart the host software, keeping the firmware.
    case hostRestart
}

/// A finished (or failed) job from the host's history.
public struct JobRecord: Sendable, Equatable, Identifiable {
    public var id: String
    public var file: String
    public var state: JobState
    public var started: Date?
    public var ended: Date?
    /// Seconds actually printing.
    public var printingTime: TimeInterval?
    /// Millimeters of filament.
    public var filamentUsed: Double?
    /// The host's own word for how the job ended (Moonraker's `klippy_shutdown`,
    /// `interrupted`…), where it has more detail than `state`.
    public var hostStatus: String?

    public init(id: String, file: String, state: JobState, started: Date? = nil, ended: Date? = nil, printingTime: TimeInterval? = nil, filamentUsed: Double? = nil, hostStatus: String? = nil) {
        self.id = id
        self.file = file
        self.state = state
        self.started = started
        self.ended = ended
        self.printingTime = printingTime
        self.filamentUsed = filamentUsed
        self.hostStatus = hostStatus
    }
}
