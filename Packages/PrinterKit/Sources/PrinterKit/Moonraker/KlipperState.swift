// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Klipper's printer objects as last reported through Moonraker, merged from the
/// subscribe snapshot and every `notify_status_update` diff since. Internal to the
/// Moonraker connector, which turns it into a neutral `PrinterSnapshot`. Every field is optional: a field is `nil`
/// until Klipper has reported it (or if the object doesn't exist, like a printer
/// without a part-cooling `fan`).
///
/// Field names follow Klipper's printer-object reference; `raw` keeps every
/// object as received, for anything not modelled here (macros, sensors…).
struct KlipperState: Sendable, Equatable {
    /// Every subscribed object, merged: `["extruder": {"temperature": 210.1, …}, …]`.
    var raw: [String: JSONValue]
    /// Klipper's monotonic clock at the last update.
    var eventTime: Double?

    var klippy: KlippyStatus
    var print: PrintStats
    var extruder: KlipperHeater
    var heaterBed: KlipperHeater
    var toolhead: Toolhead
    var virtualSDCard: VirtualSDCard
    var display: DisplayStatus
    var fan: KlipperFan
    var gcodeMove: GCodeMove

    init(raw: [String: JSONValue] = [:], eventTime: Double? = nil) {
        self.raw = raw
        self.eventTime = eventTime
        klippy = KlippyStatus(raw["webhooks"])
        print = PrintStats(raw["print_stats"])
        extruder = KlipperHeater(raw["extruder"])
        heaterBed = KlipperHeater(raw["heater_bed"])
        toolhead = Toolhead(raw["toolhead"])
        virtualSDCard = VirtualSDCard(raw["virtual_sdcard"])
        display = DisplayStatus(raw["display_status"])
        fan = KlipperFan(raw["fan"])
        gcodeMove = GCodeMove(raw["gcode_move"])
    }

    /// Applies a status diff (`{"extruder": {"temperature": 211.0}}`): objects merge
    /// field by field; fields not in the diff keep their last value.
    func merging(_ diff: [String: JSONValue], eventTime: Double? = nil) -> KlipperState {
        var merged = raw
        for (name, value) in diff {
            merged[name] = merged[name].map { $0.merging(value) } ?? value
        }
        return KlipperState(raw: merged, eventTime: eventTime ?? self.eventTime)
    }
}

// MARK: - Objects

/// Klippy's state, from the `webhooks` object (and Moonraker's klippy events).
struct KlippyStatus: Sendable, Equatable {
    var state: KlippyState?
    var message: String?

    init(state: KlippyState? = nil, message: String? = nil) {
        self.state = state
        self.message = message
    }

    init(_ json: JSONValue?) {
        state = json?["state"]?.stringValue.map(KlippyState.init(rawValue:))
        message = json?["state_message"]?.stringValue
    }
}

enum KlippyState: Sendable, Hashable {
    case ready, startup, shutdown, error, disconnected
    case other(String)

    init(rawValue: String) {
        switch rawValue {
        case "ready": self = .ready
        case "startup": self = .startup
        case "shutdown": self = .shutdown
        case "error": self = .error
        case "disconnected": self = .disconnected
        default: self = .other(rawValue)
        }
    }

    var rawValue: String {
        switch self {
        case .ready: "ready"
        case .startup: "startup"
        case .shutdown: "shutdown"
        case .error: "error"
        case .disconnected: "disconnected"
        case .other(let value): value
        }
    }
}

/// `print_stats`: the current (or last) job.
struct PrintStats: Sendable, Equatable {
    var state: PrintState?
    var filename: String?
    /// Seconds since the job started, pauses included.
    var totalDuration: Double?
    /// Seconds actually printing.
    var printDuration: Double?
    /// Millimeters of filament pushed.
    var filamentUsed: Double?
    var message: String?
    /// From `info`; only set when the slicer's G-code calls `SET_PRINT_STATS_INFO`.
    var currentLayer: Int?
    var totalLayers: Int?

    init(_ json: JSONValue?) {
        state = json?["state"]?.stringValue.map(PrintState.init(rawValue:))
        filename = json?["filename"]?.stringValue
        totalDuration = json?["total_duration"]?.doubleValue
        printDuration = json?["print_duration"]?.doubleValue
        filamentUsed = json?["filament_used"]?.doubleValue
        message = json?["message"]?.stringValue
        currentLayer = json?["info"]?["current_layer"]?.intValue
        totalLayers = json?["info"]?["total_layer"]?.intValue
    }
}

enum PrintState: Sendable, Hashable {
    case standby, printing, paused, complete, error, cancelled
    case other(String)

    init(rawValue: String) {
        switch rawValue {
        case "standby": self = .standby
        case "printing": self = .printing
        case "paused": self = .paused
        case "complete": self = .complete
        case "error": self = .error
        case "cancelled": self = .cancelled
        default: self = .other(rawValue)
        }
    }

    var rawValue: String {
        switch self {
        case .standby: "standby"
        case .printing: "printing"
        case .paused: "paused"
        case .complete: "complete"
        case .error: "error"
        case .cancelled: "cancelled"
        case .other(let value): value
        }
    }
}

/// A heater (`extruder`, `heater_bed`): °C and power 0…1.
struct KlipperHeater: Sendable, Equatable {
    var temperature: Double?
    var target: Double?
    var power: Double?
    /// Extruders only.
    var pressureAdvance: Double?

    init(_ json: JSONValue?) {
        temperature = json?["temperature"]?.doubleValue
        target = json?["target"]?.doubleValue
        power = json?["power"]?.doubleValue
        pressureAdvance = json?["pressure_advance"]?.doubleValue
    }
}

extension Position {
    /// Klipper's `[X, Y, Z, E]`.
    init?(klipper json: JSONValue?) {
        guard let values = json?.arrayValue?.compactMap(\.doubleValue), values.count >= 4 else { return nil }
        self.init(x: values[0], y: values[1], z: values[2], e: values[3])
    }
}

/// `toolhead`.
struct Toolhead: Sendable, Equatable {
    var position: Position?
    /// Axes homed since the last motor-off: `"xyz"` → `[.x, .y, .z]`.
    var homedAxes: Set<Axis>?
    var printTime: Double?
    var estimatedPrintTime: Double?
    var maxVelocity: Double?
    var maxAccel: Double?
    /// The configured travel, `position_max` − `position_min` per axis.
    var buildVolume: BuildVolume?

    init(_ json: JSONValue?) {
        position = Position(klipper: json?["position"])
        homedAxes = json?["homed_axes"]?.stringValue.map { Set($0.lowercased().compactMap { Axis(rawValue: String($0)) }) }
        printTime = json?["print_time"]?.doubleValue
        estimatedPrintTime = json?["estimated_print_time"]?.doubleValue
        maxVelocity = json?["max_velocity"]?.doubleValue
        maxAccel = json?["max_accel"]?.doubleValue
        if let high = json?["axis_maximum"]?.arrayValue?.compactMap(\.doubleValue), high.count >= 3 {
            let low = json?["axis_minimum"]?.arrayValue?.compactMap(\.doubleValue) ?? []
            let lowAt = { (i: Int) in i < low.count ? low[i] : 0 }
            buildVolume = BuildVolume(x: high[0] - lowAt(0), y: high[1] - lowAt(1), z: high[2] - lowAt(2))
        }
    }
}

/// `virtual_sdcard`: progress through the file by bytes.
struct VirtualSDCard: Sendable, Equatable {
    var filePath: String?
    /// 0…1.
    var progress: Double?
    var isActive: Bool?
    var filePosition: Int?
    var fileSize: Int?

    init(_ json: JSONValue?) {
        filePath = json?["file_path"]?.stringValue
        progress = json?["progress"]?.doubleValue
        isActive = json?["is_active"]?.boolValue
        filePosition = json?["file_position"]?.intValue
        fileSize = json?["file_size"]?.intValue
    }
}

/// `display_status`: progress as set by `M73` (or the file position), and `M117` text.
struct DisplayStatus: Sendable, Equatable {
    /// 0…1.
    var progress: Double?
    var message: String?

    init(_ json: JSONValue?) {
        progress = json?["progress"]?.doubleValue
        message = json?["message"]?.stringValue
    }
}

/// `fan`: the part-cooling fan.
struct KlipperFan: Sendable, Equatable {
    /// 0…1.
    var speed: Double?
    var rpm: Double?

    init(_ json: JSONValue?) {
        speed = json?["speed"]?.doubleValue
        rpm = json?["rpm"]?.doubleValue
    }
}

/// `gcode_move`: the speed and flow overrides (`M220`/`M221`).
struct GCodeMove: Sendable, Equatable {
    /// 1.0 = 100 %.
    var speedFactor: Double?
    /// 1.0 = 100 %.
    var extrudeFactor: Double?
    var gcodePosition: Position?
    var homingOrigin: Position?

    init(_ json: JSONValue?) {
        speedFactor = json?["speed_factor"]?.doubleValue
        extrudeFactor = json?["extrude_factor"]?.doubleValue
        gcodePosition = Position(klipper: json?["gcode_position"])
        homingOrigin = Position(klipper: json?["homing_origin"])
    }
}
