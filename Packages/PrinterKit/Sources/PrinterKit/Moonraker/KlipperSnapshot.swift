// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Klipper's object names, and how they turn into the neutral snapshot. Nothing
/// outside the Moonraker connector sees these names (forge D-39).
package enum KlipperObjects {
    /// The objects every Moonraker connection subscribes to; `nil` means every field.
    package static let base: [String: [String]?] = [
        "webhooks": nil,
        "print_stats": nil,
        "virtual_sdcard": nil,
        "display_status": nil,
        "toolhead": nil,
        "extruder": nil,
        "heater_bed": nil,
        "fan": nil,
        "gcode_move": nil,
    ]

    /// Prefixes of objects that are added to the subscription when the printer has
    /// them (from `printer.objects.list`): more nozzles, chamber and other heaters,
    /// more fans, and the objects of the current print.
    static let optionalPrefixes = [
        "extruder", "heater_generic ", "fan_generic ", "heater_fan ", "controller_fan ", "temperature_fan ",
    ]
    package static let excludeObject = "exclude_object"

    /// The subscription for a printer with these objects.
    static func subscription(base: [String: [String]?], available: [String]) -> [String: [String]?] {
        var objects = base
        for name in available where objects[name] == nil {
            if name == excludeObject || (optionalPrefixes.contains(where: { name.hasPrefix($0) }) && isHeaterOrFan(name)) {
                objects[name] = .some(nil)
            }
        }
        return objects
    }

    private static func isHeaterOrFan(_ name: String) -> Bool {
        if name.hasPrefix("extruder") {
            // `extruder`, `extruder1`…, not `extruder_stepper …`.
            return name.dropFirst("extruder".count).allSatisfy(\.isNumber)
        }
        return true
    }

    /// The role of a heater object, or `nil` if the object isn't a heater.
    package static func heaterRole(_ name: String) -> HeaterRole? {
        if name == "heater_bed" { return .bed }
        if name.hasPrefix("extruder") {
            let suffix = name.dropFirst("extruder".count)
            if suffix.isEmpty { return .nozzle(0) }
            if let n = Int(suffix) { return .nozzle(n) }
            return nil
        }
        if name.hasPrefix("heater_generic ") {
            let short = String(name.dropFirst("heater_generic ".count))
            return short.lowercased().contains("chamber") ? .chamber : .other(short)
        }
        return nil
    }

    /// The `HEATER=` name `SET_HEATER_TEMPERATURE` takes for a heater object.
    static func heaterParameter(_ name: String) -> String {
        name.hasPrefix("heater_generic ") ? String(name.dropFirst("heater_generic ".count)) : name
    }

    package static func fanRole(_ name: String) -> Fan.Role? {
        if name == "fan" { return .partCooling }
        for prefix in ["fan_generic ", "heater_fan ", "controller_fan ", "temperature_fan "] where name.hasPrefix(prefix) {
            return .other
        }
        return nil
    }

    /// The display name of an object: `"heater_generic chamber"` → `"chamber"`.
    package static func shortName(_ name: String) -> String {
        guard let space = name.firstIndex(of: " ") else { return name }
        return String(name[name.index(after: space)...])
    }
}

extension KlipperState {
    /// The neutral snapshot of this state.
    var snapshot: PrinterSnapshot {
        var snapshot = PrinterSnapshot(vendorRaw: raw)
        snapshot.firmware = klippy.firmwareState

        snapshot.heaters = raw.compactMap { name, value -> Heater? in
            guard let role = KlipperObjects.heaterRole(name), value.objectValue != nil else { return nil }
            return Heater(
                id: name, role: role, name: KlipperObjects.shortName(name),
                actual: value["temperature"]?.doubleValue,
                target: value["target"]?.doubleValue,
                power: value["power"]?.doubleValue
            )
        }
        .sorted { HeaterRole.ordered($0.role, $1.role) }

        snapshot.fans = raw.compactMap { name, value -> Fan? in
            guard let role = KlipperObjects.fanRole(name), value.objectValue != nil else { return nil }
            return Fan(id: name, role: role, name: KlipperObjects.shortName(name), speed: value["speed"]?.doubleValue, rpm: value["rpm"]?.doubleValue)
        }
        .sorted { ($0.role == .partCooling ? 0 : 1, $0.id) < ($1.role == .partCooling ? 0 : 1, $1.id) }

        if raw["print_stats"] != nil {
            snapshot.job = PrintJob(
                state: print.state?.jobState ?? .idle,
                file: print.filename.flatMap { $0.isEmpty ? nil : $0 },
                elapsed: print.totalDuration,
                printingTime: print.printDuration,
                // Moonraker sends no ETA; callers estimate from progress and say so.
                timeLeft: nil,
                filamentUsed: print.filamentUsed,
                layer: print.currentLayer,
                layerCount: print.totalLayers,
                message: print.message.flatMap { $0.isEmpty ? nil : $0 }
            )
        }
        // Progress by file position, falling back to M73.
        snapshot.progress = virtualSDCard.progress ?? display.progress
        snapshot.position = toolhead.position
        snapshot.homedAxes = toolhead.homedAxes
        snapshot.speedFactor = gcodeMove.speedFactor
        snapshot.flowFactor = gcodeMove.extrudeFactor
        snapshot.displayMessage = display.message.flatMap { $0.isEmpty ? nil : $0 }

        if let exclude = raw[KlipperObjects.excludeObject] {
            let excluded = Set(exclude["excluded_objects"]?.arrayValue?.compactMap(\.stringValue) ?? [])
            let current = exclude["current_object"]?.stringValue
            snapshot.printObjects = exclude["objects"]?.arrayValue?.compactMap { object -> PrintObject? in
                guard let name = object["name"]?.stringValue else { return nil }
                return PrintObject(
                    name: name, isExcluded: excluded.contains(name), isCurrent: name == current,
                    center: object["center"]?.arrayValue?.compactMap(\.doubleValue)
                )
            } ?? []
        }
        return snapshot
    }
}

extension KlippyStatus {
    var firmwareState: FirmwareState {
        switch state {
        case nil: .unknown
        case .ready: .ready
        case .startup: .starting(message: message)
        case .shutdown, .error: .halted(message: message)
        case .disconnected: .disconnected(message: message)
        case .other: .starting(message: message)
        }
    }
}

extension PrintState {
    var jobState: JobState {
        switch self {
        case .standby: .idle
        case .printing: .printing
        case .paused: .paused
        case .complete: .complete
        case .cancelled: .cancelled
        case .error: .error
        case .other(let value): .other(value)
        }
    }
}
