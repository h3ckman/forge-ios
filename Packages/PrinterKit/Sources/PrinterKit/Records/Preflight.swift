// SPDX-License-Identifier: MPL-2.0
import Foundation

/// What a print needs from the printer, as far as the file or its slice record says.
public struct PrintRequirements: Sendable, Hashable {
    /// Millimetres.
    public var nozzleDiameter: Double?
    /// "PLA", "PETG".
    public var material: String?
    /// The bed footprint the file was sliced for, in millimetres.
    public var bedWidth: Double?
    public var bedDepth: Double?

    public init(nozzleDiameter: Double? = nil, material: String? = nil, bedWidth: Double? = nil, bedDepth: Double? = nil) {
        self.nozzleDiameter = nozzleDiameter
        self.material = material
        self.bedWidth = bedWidth
        self.bedDepth = bedDepth
    }
}

/// Something in the printer's own records that a long print should wait for: the
/// printer doctor's findings (forge D-50), worded by the app.
public enum PreflightConcern: Sendable, Hashable {
    /// The last job stopped because a temperature reading was wrong (a glitch, a sensor out of range).
    case lastJobEndedBySensorFault(HeaterRole?)
    /// This heater's reading keeps jumping while its target holds.
    case sensorGlitching(HeaterRole, count: Int)
    /// The link to a controller board failed (`Timer too close`, lost communication).
    case connectionUnstable
}

/// One line of the preflight.
public struct PreflightCheck: Sendable, Hashable, Identifiable {
    public enum ID: String, Sendable, Hashable, CaseIterable {
        /// Connected, firmware ready, no job running.
        case printerReady
        /// No heater already has a target (something else is warming the printer).
        case heatersIdle
        /// The person has looked at the bed, with the latest webcam frame when there's a camera.
        case bedClear
        /// The person has checked the filament.
        case filamentLoaded
        /// The file's nozzle against the hardware snapshot.
        case nozzle
        /// The file's material against what's loaded.
        case material
        /// The bed the file was sliced for against the printer's.
        case bedSize
        /// What the printer doctor found in the printer's logs (forge D-50).
        case printerHealth
    }

    public enum Outcome: Sendable, Hashable {
        /// Checked and fine.
        case passed
        /// Checked and doubtful: the person must acknowledge it to start.
        case warning(Issue)
        /// Checked and wrong: the print can't start until it's fixed.
        case failed(Issue)
        /// Only the person can check it.
        case confirm
    }

    public enum Issue: Sendable, Hashable {
        case notConnected
        case firmware(FirmwareState)
        /// The firmware doesn't report whether it's ready.
        case firmwareUnknown
        case busy(JobState)
        /// These heaters already have a target.
        case heating([Heater.ID])
        /// Millimetres: what the file needs, and what the hardware snapshot says is fitted.
        case nozzleMismatch(file: Double, fitted: Double)
        /// The file's nozzle; nothing is recorded for the printer.
        case nozzleUnrecorded(file: Double)
        case materialMismatch(file: String, loaded: String)
        /// The file's material; nothing is recorded as loaded.
        case materialUnrecorded(file: String)
        /// The file's bed is larger than the printer's.
        case bedTooSmall(fileWidth: Double, fileDepth: Double, printer: BuildVolume)
        /// The printer doctor's concerns, worst first.
        case health([PreflightConcern])
    }

    public var id: ID
    public var outcome: Outcome
    /// Show the latest webcam frame with this check.
    public var showsWebcam: Bool

    public init(_ id: ID, _ outcome: Outcome, showsWebcam: Bool = false) {
        self.id = id
        self.outcome = outcome
        self.showsWebcam = showsWebcam
    }

    /// The person must tick it: a confirmation, or a warning to acknowledge.
    public var needsPerson: Bool {
        switch outcome {
        case .confirm, .warning: true
        case .passed, .failed: false
        }
    }

    public var isFailed: Bool { if case .failed = outcome { true } else { false } }
}

/// The checklist before a remote start (forge D-17), built from what the connection can
/// tell: checks it can't make are left out or become plain confirmations (D-39's update to
/// D-17). Starting needs a `Clearance`, which only a passing preflight hands out.
public struct Preflight: Sendable, Hashable {
    public let checks: [PreflightCheck]

    public init(
        connected: Bool,
        snapshot: PrinterSnapshot,
        capabilities: Set<PrinterCapability>,
        machine: MachineDefinition? = nil,
        hardware: HardwareSnapshot? = nil,
        requirements: PrintRequirements = PrintRequirements(),
        concerns: [PreflightConcern] = []
    ) {
        var checks = [PreflightCheck(.printerReady, Self.readiness(connected: connected, snapshot: snapshot))]

        let heating = snapshot.heaters.filter { ($0.target ?? 0) > 0 }.map(\.id)
        if !snapshot.heaters.isEmpty {
            checks.append(PreflightCheck(.heatersIdle, heating.isEmpty ? .passed : .warning(.heating(heating))))
        }

        checks.append(PreflightCheck(.bedClear, .confirm, showsWebcam: capabilities.contains(.webcams)))

        if let file = requirements.nozzleDiameter {
            if let fitted = hardware?.nozzleDiameter {
                checks.append(PreflightCheck(.nozzle, abs(file - fitted) < 0.005 ? .passed : .failed(.nozzleMismatch(file: file, fitted: fitted))))
            } else {
                checks.append(PreflightCheck(.nozzle, .warning(.nozzleUnrecorded(file: file))))
            }
        }

        if let file = requirements.material {
            let active = snapshot.materialSlots.first(where: \.isActive)?.material
            if let loaded = active ?? hardware?.loadedMaterial {
                let same = file.trimmingCharacters(in: .whitespaces).caseInsensitiveCompare(loaded.trimmingCharacters(in: .whitespaces)) == .orderedSame
                checks.append(PreflightCheck(.material, same ? .passed : .warning(.materialMismatch(file: file, loaded: loaded))))
            } else {
                checks.append(PreflightCheck(.material, .warning(.materialUnrecorded(file: file))))
            }
        }

        if let width = requirements.bedWidth, let depth = requirements.bedDepth, let volume = machine?.buildVolume {
            checks.append(PreflightCheck(.bedSize, volume.fits(width: width, depth: depth) ? .passed : .warning(.bedTooSmall(fileWidth: width, fileDepth: depth, printer: volume))))
        }

        if !concerns.isEmpty {
            checks.append(PreflightCheck(.printerHealth, .warning(.health(concerns))))
        }

        checks.append(PreflightCheck(.filamentLoaded, .confirm))
        self.checks = checks
    }

    /// The checks the person must tick.
    public var needsPerson: [PreflightCheck.ID] { checks.filter(\.needsPerson).map(\.id) }

    /// A check failed: no start until it's fixed.
    public var isBlocked: Bool { checks.contains(where: \.isFailed) }

    /// Permission to start, when nothing failed and the person ticked every check that needs them.
    public func clearance(confirmed: Set<PreflightCheck.ID>) -> Clearance? {
        guard !isBlocked, Set(needsPerson).isSubset(of: confirmed) else { return nil }
        return Clearance(preflight: self)
    }

    /// Whether the printer can take a print now: the one check the connection makes on its own.
    public static func readiness(connected: Bool, snapshot: PrinterSnapshot) -> PreflightCheck.Outcome {
        guard connected else { return .failed(.notConnected) }
        switch snapshot.firmware {
        case .halted, .starting, .disconnected: return .failed(.firmware(snapshot.firmware))
        case .ready, .unknown: break
        }
        if let state = snapshot.job?.state, state == .printing || state == .paused {
            return .failed(.busy(state))
        }
        return snapshot.firmware == .unknown ? .warning(.firmwareUnknown) : .passed
    }
}

/// Proof that a preflight passed and the person confirmed it. Only `Preflight` makes one.
public struct Clearance: Sendable, Hashable {
    public let preflight: Preflight
    fileprivate init(preflight: Preflight) { self.preflight = preflight }
}

/// Why Upload and print didn't start a print, and whether the file reached the printer,
/// so the app can say what to do next (send again, or start it from the printer).
public enum PrintStartError: Error, Sendable, Equatable {
    /// The upload failed; nothing is on the printer and nothing started.
    case uploadFailed(PrinterError)
    /// The file is on the printer, but the printer stopped being ready while the person
    /// read the preflight; nothing was started.
    case noLongerReady(PreflightCheck.Issue, uploadedAs: String)
    /// The file is on the printer, but the printer refused to start it or the request failed.
    case startFailed(PrinterError, uploadedAs: String)

    /// Where the file is on the printer, when the upload got that far.
    public var uploadedFile: String? {
        switch self {
        case .uploadFailed: nil
        case .noLongerReady(_, let path), .startFailed(_, let path): path
        }
    }

    /// The connection's own error, when there was one.
    public var underlying: PrinterError? {
        switch self {
        case .uploadFailed(let error), .startFailed(let error, _): error
        case .noLongerReady: nil
        }
    }
}

extension PrintStartError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .uploadFailed(let error): "The upload failed: \(error.localizedDescription)"
        case .noLongerReady(_, let path): "The printer is no longer ready; nothing was started. The file is on the printer as \(path)."
        case .startFailed(let error, let path): "The print didn't start: \(error.localizedDescription) The file is on the printer as \(path)."
        }
    }
}

/// Uploading and starting a print in one step, through any connection that takes files
/// and controls jobs.
public enum PrintStart {
    /// Uploads the file, checks once more that the printer is ready (it may have changed
    /// while the person read the preflight), then starts it. Throws `PrintStartError`, which
    /// says whether the file is on the printer; never starts a printer that is no longer ready.
    /// Cancellation is passed on as `CancellationError` or `PrinterError.cancelled`.
    public static func uploadAndPrint(
        _ data: Data, filename: String,
        on connection: any FileUploading & JobControlling,
        clearance: Clearance
    ) async throws -> UploadResult {
        _ = clearance
        let uploaded: UploadResult
        do {
            uploaded = try await connection.upload(data, filename: filename, options: UploadOptions(startPrint: false))
        } catch {
            throw failure(error) { .uploadFailed($0) }
        }
        let path = uploaded.file.path
        let state = await connection.connectionState
        let snapshot = await connection.currentSnapshot
        if case .failed(let issue) = Preflight.readiness(connected: state == .connected, snapshot: snapshot) {
            throw PrintStartError.noLongerReady(issue, uploadedAs: path)
        }
        do {
            try await connection.startPrint(path)
        } catch {
            throw failure(error) { .startFailed($0, uploadedAs: path) }
        }
        var result = uploaded
        result.printStarted = true
        return result
    }

    private static func failure(_ error: any Error, _ wrap: (PrinterError) -> PrintStartError) -> any Error {
        if error is CancellationError || error as? PrinterError == .cancelled { return error }
        return wrap(error as? PrinterError ?? .transport(error.localizedDescription))
    }
}
