// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Something that happened to a print, worked out from two snapshots in a row. Notifications,
/// Live Activities and (later) the hub's pushes are all driven by these, so every surface
/// agrees on what happened.
public enum PrintEvent: Sendable, Equatable {
    /// A job began printing.
    case started(file: String?)
    /// The first layer is down: the moment to look at the bed.
    case firstLayerDone(file: String?)
    case paused(file: String?, message: String?)
    case resumed(file: String?)
    case finished(file: String?, printingTime: TimeInterval?)
    case cancelled(file: String?, message: String?)
    case failed(file: String?, message: String?)

    /// The job's file, as the host names it.
    public var file: String? {
        switch self {
        case .started(let f), .firstLayerDone(let f), .resumed(let f): f
        case .paused(let f, _), .cancelled(let f, _), .failed(let f, _): f
        case .finished(let f, _): f
        }
    }

    /// The job is over (finished, cancelled or failed).
    public var endsJob: Bool {
        switch self {
        case .finished, .cancelled, .failed: true
        default: false
        }
    }
}

/// Turns a stream of snapshots into `PrintEvent`s. Feed it every snapshot in order.
///
/// The first snapshot only sets the baseline: connecting to a printer mid-print reports
/// nothing that happened before. Snapshots without a job (the connector can't tell, or the
/// link dropped) are skipped, so a reconnect doesn't look like a job ending.
public struct PrintEventDetector: Sendable {
    private var state: JobState?
    private var file: String?
    private var firstLayerReported = false

    public init() {}

    public mutating func receive(_ snapshot: PrinterSnapshot) -> [PrintEvent] {
        guard let job = snapshot.job else { return [] }
        defer {
            state = job.state
            file = job.file
        }
        guard let before = state else {
            // Joined mid-print: past the first layer already counts as reported.
            firstLayerReported = Self.pastFirstLayer(job)
            return []
        }
        var events: [PrintEvent] = []
        let wasActive = before == .printing || before == .paused
        let sameJob = job.file == nil || file == nil || job.file == file

        switch job.state {
        case .printing:
            if before == .paused, sameJob {
                events.append(.resumed(file: job.file))
            } else if before != .printing || !sameJob {
                firstLayerReported = false
                events.append(.started(file: job.file))
            }
            if !firstLayerReported, Self.pastFirstLayer(job) {
                firstLayerReported = true
                events.append(.firstLayerDone(file: job.file))
            }
        case .paused where before == .printing:
            events.append(.paused(file: job.file, message: job.message))
        case .complete where wasActive:
            events.append(.finished(file: job.file ?? file, printingTime: job.printingTime))
        case .cancelled where wasActive:
            events.append(.cancelled(file: job.file ?? file, message: job.message))
        case .error where wasActive:
            events.append(.failed(file: job.file ?? file, message: job.message ?? snapshot.firmware.message))
        default:
            break
        }
        return events
    }

    /// Printing the second layer or later. Without layer numbers there's no telling, so no
    /// first-layer event.
    static func pastFirstLayer(_ job: PrintJob) -> Bool {
        guard let layer = job.layer else { return false }
        return layer >= 2
    }
}
