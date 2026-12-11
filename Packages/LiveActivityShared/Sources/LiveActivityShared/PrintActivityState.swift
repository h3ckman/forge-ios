// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// What the print Live Activity shows, as it changes. The app sets it from its printer
/// connection; a hub or relay may later push the same JSON as an ActivityKit
/// `content-state` (spec/print-activity-state.schema.json). Plain values only, so the
/// payload is the same whoever sends it: times are Unix seconds, temperatures °C.
public struct PrintActivityState: Codable, Hashable, Sendable {
    /// Where the print stands. The raw values are the payload's.
    public enum Phase: String, Codable, Hashable, Sendable, CaseIterable {
        case printing, paused, finished, cancelled, failed
        /// The app lost the printer; the last values may be stale.
        case offline

        /// The job is over: the activity ends with this state.
        public var isFinal: Bool { self == .finished || self == .cancelled || self == .failed }
    }

    /// A heater's reading and target, °C.
    public struct Temperature: Codable, Hashable, Sendable {
        public var actual: Double
        public var target: Double?

        public init(actual: Double, target: Double? = nil) {
            self.actual = actual
            self.target = target
        }
    }

    public var phase: Phase
    /// 0…1.
    public var progress: Double?
    public var layer: Int?
    public var layerCount: Int?
    /// When the print should be done, Unix seconds.
    public var endsAt: Double?
    /// The end time is worked out from file progress, not the printer's own estimate.
    public var endIsEstimate: Bool
    public var nozzle: Temperature?
    public var bed: Temperature?
    /// The printer's message (a pause or error reason), or the printer doctor's finding.
    public var message: String?

    public init(phase: Phase, progress: Double? = nil, layer: Int? = nil, layerCount: Int? = nil, endsAt: Double? = nil,
                endIsEstimate: Bool = false, nozzle: Temperature? = nil, bed: Temperature? = nil, message: String? = nil) {
        self.phase = phase
        self.progress = progress
        self.layer = layer
        self.layerCount = layerCount
        self.endsAt = endsAt
        self.endIsEstimate = endIsEstimate
        self.nozzle = nozzle
        self.bed = bed
        self.message = message
    }

    public var endDate: Date? { endsAt.map(Date.init(timeIntervalSince1970:)) }

    /// Worth sending as an update: the phase, layer, temperatures (to the degree) or message
    /// changed, progress moved by a percent, or the end time moved by a minute. ActivityKit
    /// budgets updates; the countdown runs on its own between them.
    public func differsNoticeably(from old: PrintActivityState) -> Bool {
        if phase != old.phase || layer != old.layer || layerCount != old.layerCount || message != old.message { return true }
        if Self.rounded(nozzle) != Self.rounded(old.nozzle) || Self.rounded(bed) != Self.rounded(old.bed) { return true }
        if abs((progress ?? 0) - (old.progress ?? 0)) >= 0.01 || (progress == nil) != (old.progress == nil) { return true }
        if abs((endsAt ?? 0) - (old.endsAt ?? 0)) >= 60 || (endsAt == nil) != (old.endsAt == nil) { return true }
        return false
    }

    private static func rounded(_ t: Temperature?) -> [Double?] {
        guard let t else { return [] }
        return [t.actual.rounded(), t.target?.rounded()]
    }
}

/// What doesn't change during a print: the printer and the file.
public struct PrintActivityInfo: Codable, Hashable, Sendable {
    /// The saved printer's name.
    public var printerName: String
    /// The file printing, as the host names it.
    public var file: String

    public init(printerName: String, file: String) {
        self.printerName = printerName
        self.file = file
    }

    /// The file name without folders or the G-code extension, for small spaces.
    public var shortFile: String {
        let name = (file as NSString).lastPathComponent
        for suffix in [".gcode", ".bgcode", ".g", ".gco"] where name.lowercased().hasSuffix(suffix) {
            return String(name.dropLast(suffix.count))
        }
        return name
    }
}
