// SPDX-License-Identifier: MPL-2.0
import Foundation

/// The printer as last reported, in words no connector owns (forge D-39). Every
/// field is optional or empty until the connector reports it, and stays that way
/// if it never can: an export-only connection has an empty snapshot.
///
/// Anything the neutral model doesn't cover is in `vendorRaw`, as the host sent it
/// (Klipper's objects for Moonraker; OctoPrint's `current` message).
public struct PrinterSnapshot: Sendable, Equatable {
    public var firmware: FirmwareState
    /// Every heater the printer has, nozzles first, then the bed, the chamber, others.
    public var heaters: [Heater]
    /// The current or last job; `nil` if the connector can't tell.
    public var job: PrintJob?
    /// Progress through the current job, 0…1.
    public var progress: Double?
    /// The toolhead in mm.
    public var position: Position?
    /// Axes homed since the motors were last turned off.
    public var homedAxes: Set<Axis>?
    /// Speed override, 1.0 = 100 %.
    public var speedFactor: Double?
    /// Flow override, 1.0 = 100 %.
    public var flowFactor: Double?
    public var fans: [Fan]
    /// Slots of a multi-material unit (`MaterialSystem`).
    public var materialSlots: [MaterialSlot]
    /// Objects of the current print, for `ExcludingObjects`.
    public var printObjects: [PrintObject]
    /// A message from the printer's display (`M117`), if any.
    public var displayMessage: String?
    /// Everything the host reported, unmodelled, for whoever needs more.
    public var vendorRaw: [String: JSONValue]

    public init(
        firmware: FirmwareState = .unknown,
        heaters: [Heater] = [],
        job: PrintJob? = nil,
        progress: Double? = nil,
        position: Position? = nil,
        homedAxes: Set<Axis>? = nil,
        speedFactor: Double? = nil,
        flowFactor: Double? = nil,
        fans: [Fan] = [],
        materialSlots: [MaterialSlot] = [],
        printObjects: [PrintObject] = [],
        displayMessage: String? = nil,
        vendorRaw: [String: JSONValue] = [:]
    ) {
        self.firmware = firmware
        self.heaters = heaters
        self.job = job
        self.progress = progress
        self.position = position
        self.homedAxes = homedAxes
        self.speedFactor = speedFactor
        self.flowFactor = flowFactor
        self.fans = fans
        self.materialSlots = materialSlots
        self.printObjects = printObjects
        self.displayMessage = displayMessage
        self.vendorRaw = vendorRaw
    }

    /// The heater with this id.
    public func heater(_ id: Heater.ID) -> Heater? { heaters.first { $0.id == id } }
    /// The first heater with this role.
    public func heater(role: HeaterRole) -> Heater? { heaters.first { $0.role == role } }

    /// Whether a job is running or paused.
    public var hasActiveJob: Bool {
        switch job?.state {
        case .printing, .paused: true
        default: false
        }
    }
}

/// The firmware's state, as far as the connector can tell.
public enum FirmwareState: Sendable, Hashable {
    /// The connector can't see the firmware (export only), or hasn't heard yet.
    case unknown
    /// Starting up or connecting to the board.
    case starting(message: String?)
    case ready
    /// Stopped: an emergency stop, a firmware error. Needs a restart (`RecoveryAction`).
    case halted(message: String?)
    /// The host has no link to the firmware (Klipper not running, serial not connected).
    case disconnected(message: String?)

    public var isReady: Bool { self == .ready }

    /// The state's message, if it has one.
    public var message: String? {
        switch self {
        case .starting(let message), .halted(let message), .disconnected(let message): message
        case .unknown, .ready: nil
        }
    }
}

/// What a heater heats.
public enum HeaterRole: Sendable, Hashable {
    /// Nozzle `n`, from 0.
    case nozzle(Int)
    case bed
    case chamber
    /// Anything else, by the host's name for it.
    case other(String)

    /// Display order: nozzles, bed, chamber, others.
    var sortKey: (Int, Int, String) {
        switch self {
        case .nozzle(let n): (0, n, "")
        case .bed: (1, 0, "")
        case .chamber: (2, 0, "")
        case .other(let name): (3, 0, name)
        }
    }

    static func ordered(_ a: HeaterRole, _ b: HeaterRole) -> Bool { a.sortKey < b.sortKey }
}

/// A heater, °C.
public struct Heater: Sendable, Equatable, Identifiable {
    /// The connector's id for it, used to set its target (`TemperatureControlling`).
    public typealias ID = String

    public var id: ID
    public var role: HeaterRole
    /// The host's name for it.
    public var name: String
    public var actual: Double?
    public var target: Double?
    /// Heater power 0…1, where reported.
    public var power: Double?

    public init(id: ID, role: HeaterRole, name: String, actual: Double? = nil, target: Double? = nil, power: Double? = nil) {
        self.id = id
        self.role = role
        self.name = name
        self.actual = actual
        self.target = target
        self.power = power
    }
}

/// The state of a print job.
public enum JobState: Sendable, Hashable {
    /// Nothing printing.
    case idle
    case printing
    case paused
    case complete
    case cancelled
    case error
    case other(String)
}

/// The current or last job.
public struct PrintJob: Sendable, Equatable {
    public var state: JobState
    /// The file being printed, as the host names it.
    public var file: String?
    /// Seconds since the job started, pauses included.
    public var elapsed: TimeInterval?
    /// Seconds actually printing.
    public var printingTime: TimeInterval?
    /// Seconds left, when the host estimates it. Otherwise callers may estimate from
    /// `progress` and say so.
    public var timeLeft: TimeInterval?
    /// Millimeters of filament used so far.
    public var filamentUsed: Double?
    /// The current layer and the total, when the G-code reports them.
    public var layer: Int?
    public var layerCount: Int?
    /// The host's message about the job (an error, a pause reason).
    public var message: String?

    public init(
        state: JobState, file: String? = nil, elapsed: TimeInterval? = nil, printingTime: TimeInterval? = nil,
        timeLeft: TimeInterval? = nil, filamentUsed: Double? = nil, layer: Int? = nil, layerCount: Int? = nil, message: String? = nil
    ) {
        self.state = state
        self.file = file
        self.elapsed = elapsed
        self.printingTime = printingTime
        self.timeLeft = timeLeft
        self.filamentUsed = filamentUsed
        self.layer = layer
        self.layerCount = layerCount
        self.message = message
    }
}

/// A position in mm.
public struct Position: Sendable, Equatable {
    public var x: Double
    public var y: Double
    public var z: Double
    /// The extruder, where reported.
    public var e: Double?

    public init(x: Double, y: Double, z: Double, e: Double? = nil) {
        self.x = x
        self.y = y
        self.z = z
        self.e = e
    }
}

public enum Axis: String, Sendable, Hashable, CaseIterable {
    case x, y, z
}

/// A fan, speed 0…1.
public struct Fan: Sendable, Equatable, Identifiable {
    public enum Role: Sendable, Hashable {
        /// The part-cooling fan.
        case partCooling
        case other
    }

    public var id: String
    public var role: Role
    public var name: String
    public var speed: Double?
    public var rpm: Double?

    public init(id: String, role: Role, name: String, speed: Double? = nil, rpm: Double? = nil) {
        self.id = id
        self.role = role
        self.name = name
        self.speed = speed
        self.rpm = rpm
    }
}

/// A slot of a multi-material unit.
public struct MaterialSlot: Sendable, Equatable, Identifiable {
    public typealias ID = String
    public var id: ID
    public var name: String?
    /// `"PLA"`, `"PETG"`…
    public var material: String?
    /// `#RRGGBB`.
    public var color: String?
    /// Fraction left, 0…1, where the unit measures it.
    public var remaining: Double?
    public var isActive: Bool

    public init(id: ID, name: String? = nil, material: String? = nil, color: String? = nil, remaining: Double? = nil, isActive: Bool = false) {
        self.id = id
        self.name = name
        self.material = material
        self.color = color
        self.remaining = remaining
        self.isActive = isActive
    }
}

/// An object of the current print (from the slicer's object labels).
public struct PrintObject: Sendable, Equatable, Identifiable {
    public var name: String
    public var isExcluded: Bool
    public var isCurrent: Bool
    /// The object's centre on the bed (x, y mm), where known.
    public var center: [Double]?
    public var id: String { name }

    public init(name: String, isExcluded: Bool = false, isCurrent: Bool = false, center: [Double]? = nil) {
        self.name = name
        self.isExcluded = isExcluded
        self.isCurrent = isCurrent
        self.center = center
    }
}
