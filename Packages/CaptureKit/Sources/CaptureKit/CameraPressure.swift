// SPDX-License-Identifier: MPL-2.0
import Foundation

/// How hard the phone is working while the camera runs: AVFoundation's system pressure
/// (`AVCaptureDevice.systemPressureState`) for Scan's photos, `ProcessInfo.thermalState` under
/// ARKit. Under pressure the phone slows the camera and LiDAR down, so depth gets less accurate;
/// the camera page says so and the depth mesh turns off first (docs/plans/create-camera.md, E8).
public struct CameraPressure: Sendable, Hashable {
    public enum Level: Int, Sendable, Comparable, CaseIterable {
        case nominal, fair, serious, critical

        public static func < (a: Level, b: Level) -> Bool { a.rawValue < b.rawValue }
    }

    /// What causes it, as `AVCaptureSystemPressureState.Factors` reports it (same bits).
    public struct Factors: OptionSet, Sendable, Hashable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let systemTemperature = Factors(rawValue: 1 << 0)
        public static let peakPower = Factors(rawValue: 1 << 1)
        public static let depthModuleTemperature = Factors(rawValue: 1 << 2)
        public static let cameraTemperature = Factors(rawValue: 1 << 3)
        /// iOS 27: the phone would shut down within 30 seconds if the load stayed.
        public static let batteryStress = Factors(rawValue: 1 << 4)

        public static let heat: Factors = [.systemTemperature, .depthModuleTemperature, .cameraTemperature]
        public static let battery: Factors = [.peakPower, .batteryStress]
    }

    public var level: Level
    public var factors: Factors

    public init(level: Level = .nominal, factors: Factors = []) {
        self.level = level
        self.factors = factors
    }

    public static let nominal = CameraPressure()

    /// From AVFoundation's pressure level name (`nominal`, `fair`, `serious`, `critical`,
    /// `shutdown`) and factor bits.
    public init(captureLevel: String, factors: UInt) {
        let level: Level = switch captureLevel {
        case "fair": .fair
        case "serious": .serious
        case "critical", "shutdown": .critical
        default: .nominal
        }
        self.init(level: level, factors: Factors(rawValue: factors))
    }

    /// From the phone's thermal state, which is all ARKit's sessions offer.
    public init(thermalState: ProcessInfo.ThermalState) {
        let level: Level = switch thermalState {
        case .fair: .fair
        case .serious: .serious
        case .critical: .critical
        default: .nominal
        }
        self.init(level: level, factors: level > .nominal ? .systemTemperature : [])
    }

    /// Worth telling the person and shedding work for: the phone has started throttling the
    /// camera (`serious` and up). `fair` passes unnoticed.
    public var isElevated: Bool { level >= .serious }

    /// What to tell the person, ahead of `CaptureConditions.hints`.
    public enum Hint: Sendable, Hashable {
        /// "Phone is warm: depth may be less accurate".
        case phoneWarm
        /// The battery can't keep up with the camera's load.
        case batteryStrained
    }

    /// The hint to show, if any: the battery when that is all it is, else the heat.
    public var hint: Hint? {
        guard isElevated else { return nil }
        if !factors.isEmpty, factors.isDisjoint(with: .heat), !factors.isDisjoint(with: .battery) { return .batteryStrained }
        return .phoneWarm
    }
}
