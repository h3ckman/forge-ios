// SPDX-License-Identifier: MPL-2.0
import Foundation

/// The printer as last reported, merged from the subscribe snapshot and every
/// `notify_status_update` diff since. Every field is optional: a field is `nil`
/// until Klipper has reported it (or if the object doesn't exist, like a printer
/// without a part-cooling `fan`).
///
/// Field names follow Klipper's printer-object reference; `raw` keeps every
/// object as received, for anything not modelled here (macros, sensors…).
public struct PrinterState: Sendable, Equatable {
    /// Every subscribed object, merged: `["extruder": {"temperature": 210.1, …}, …]`.
    public var raw: [String: JSONValue]
    /// Klipper's monotonic clock at the last update.
    public var eventTime: Double?

    public var klippy: KlippyStatus
    public var print: PrintStats
    public var extruder: Heater
    public var heaterBed: Heater
    public var toolhead: Toolhead
    public var virtualSDCard: VirtualSDCard
    public var display: DisplayStatus
    public var fan: Fan
    public var gcodeMove: GCodeMove

    public init(raw: [String: JSONValue] = [:], eventTime: Double? = nil) {
        self.raw = raw
        self.eventTime = eventTime
        klippy = KlippyStatus(raw["webhooks"])
        print = PrintStats(raw["print_stats"])
        extruder = Heater(raw["extruder"])
        heaterBed = Heater(raw["heater_bed"])
        toolhead = Toolhead(raw["toolhead"])
        virtualSDCard = VirtualSDCard(raw["virtual_sdcard"])
        display = DisplayStatus(raw["display_status"])
        fan = Fan(raw["fan"])
        gcodeMove = GCodeMove(raw["gcode_move"])
    }

    /// Applies a status diff (`{"extruder": {"temperature": 211.0}}`): objects merge
    /// field by field; fields not in the diff keep their last value.
    public func merging(_ diff: [String: JSONValue], eventTime: Double? = nil) -> PrinterState {
        var merged = raw
        for (name, value) in diff {
            merged[name] = merged[name].map { $0.merging(value) } ?? value
        }
        return PrinterState(raw: merged, eventTime: eventTime ?? self.eventTime)
    }
}

// MARK: - Objects

/// Klippy's state, from the `webhooks` object (and Moonraker's klippy events).
public struct KlippyStatus: Sendable, Equatable {
    public var state: KlippyState?
    public var message: String?

    public init(state: KlippyState? = nil, message: String? = nil) {
        self.state = state
        self.message = message
    }

    init(_ json: JSONValue?) {
        state = json?["state"]?.stringValue.map(KlippyState.init(rawValue:))
        message = json?["state_message"]?.stringValue
    }
}

public enum KlippyState: Sendable, Hashable {
    case ready, startup, shutdown, error, disconnected
    case other(String)

    public init(rawValue: String) {
        switch rawValue {
        case "ready": self = .ready
        case "startup": self = .startup
        case "shutdown": self = .shutdown
        case "error": self = .error
        case "disconnected": self = .disconnected
        default: self = .other(rawValue)
        }
    }

    public var rawValue: String {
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
public struct PrintStats: Sendable, Equatable {
    public var state: PrintState?
    public var filename: String?
    /// Seconds since the job started, pauses included.
    public var totalDuration: Double?
    /// Seconds actually printing.
    public var printDuration: Double?
    /// Millimeters of filament pushed.
    public var filamentUsed: Double?
    public var message: String?
    /// From `info`; only set when the slicer's G-code calls `SET_PRINT_STATS_INFO`.
    public var currentLayer: Int?
    public var totalLayers: Int?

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

public enum PrintState: Sendable, Hashable {
    case standby, printing, paused, complete, error, cancelled
    case other(String)

    public init(rawValue: String) {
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

    public var rawValue: String {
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
public struct Heater: Sendable, Equatable {
    public var temperature: Double?
    public var target: Double?
    public var power: Double?
    /// Extruders only.
    public var pressureAdvance: Double?

    init(_ json: JSONValue?) {
        temperature = json?["temperature"]?.doubleValue
        target = json?["target"]?.doubleValue
        power = json?["power"]?.doubleValue
        pressureAdvance = json?["pressure_advance"]?.doubleValue
    }
}

/// A position in mm, Klipper's `[X, Y, Z, E]`.
public struct Position: Sendable, Equatable {
    public var x: Double
    public var y: Double
    public var z: Double
    public var e: Double

    public init(x: Double, y: Double, z: Double, e: Double) {
        self.x = x
        self.y = y
        self.z = z
        self.e = e
    }

    init?(_ json: JSONValue?) {
        guard let values = json?.arrayValue?.compactMap(\.doubleValue), values.count >= 4 else { return nil }
        self.init(x: values[0], y: values[1], z: values[2], e: values[3])
    }
}

public enum Axis: String, Sendable, Hashable, CaseIterable {
    case x, y, z
}

/// `toolhead`.
public struct Toolhead: Sendable, Equatable {
    public var position: Position?
    /// Axes homed since the last motor-off: `"xyz"` → `[.x, .y, .z]`.
    public var homedAxes: Set<Axis>?
    public var printTime: Double?
    public var estimatedPrintTime: Double?
    public var maxVelocity: Double?
    public var maxAccel: Double?

    init(_ json: JSONValue?) {
        position = Position(json?["position"])
        homedAxes = json?["homed_axes"]?.stringValue.map { Set($0.lowercased().compactMap { Axis(rawValue: String($0)) }) }
        printTime = json?["print_time"]?.doubleValue
        estimatedPrintTime = json?["estimated_print_time"]?.doubleValue
        maxVelocity = json?["max_velocity"]?.doubleValue
        maxAccel = json?["max_accel"]?.doubleValue
    }
}

/// `virtual_sdcard`: progress through the file by bytes.
public struct VirtualSDCard: Sendable, Equatable {
    public var filePath: String?
    /// 0…1.
    public var progress: Double?
    public var isActive: Bool?
    public var filePosition: Int?
    public var fileSize: Int?

    init(_ json: JSONValue?) {
        filePath = json?["file_path"]?.stringValue
        progress = json?["progress"]?.doubleValue
        isActive = json?["is_active"]?.boolValue
        filePosition = json?["file_position"]?.intValue
        fileSize = json?["file_size"]?.intValue
    }
}

/// `display_status`: progress as set by `M73` (or the file position), and `M117` text.
public struct DisplayStatus: Sendable, Equatable {
    /// 0…1.
    public var progress: Double?
    public var message: String?

    init(_ json: JSONValue?) {
        progress = json?["progress"]?.doubleValue
        message = json?["message"]?.stringValue
    }
}

/// `fan`: the part-cooling fan.
public struct Fan: Sendable, Equatable {
    /// 0…1.
    public var speed: Double?
    public var rpm: Double?

    init(_ json: JSONValue?) {
        speed = json?["speed"]?.doubleValue
        rpm = json?["rpm"]?.doubleValue
    }
}

/// `gcode_move`: the speed and flow overrides (`M220`/`M221`).
public struct GCodeMove: Sendable, Equatable {
    /// 1.0 = 100 %.
    public var speedFactor: Double?
    /// 1.0 = 100 %.
    public var extrudeFactor: Double?
    public var gcodePosition: Position?
    public var homingOrigin: Position?

    init(_ json: JSONValue?) {
        speedFactor = json?["speed_factor"]?.doubleValue
        extrudeFactor = json?["extrude_factor"]?.doubleValue
        gcodePosition = Position(json?["gcode_position"])
        homingOrigin = Position(json?["homing_origin"])
    }
}
