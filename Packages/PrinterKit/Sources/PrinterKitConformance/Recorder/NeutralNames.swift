// SPDX-License-Identifier: MPL-2.0
import Foundation
import PrinterKit

/// Stand-ins for what identifies a person or their network, the same one each time a
/// value appears: the first user is `user1` everywhere, `parts/cube.gcode` is
/// `folder1/file1.gcode` in the listing, the job and the request that started it.
///
/// Text leaves here only as a stand-in, as a word from a fixed list, or as a version
/// number, so nothing a host sends reaches a recording by default.
struct NeutralNames {
    enum Kind: String {
        case user, session, host, printer, profile, folder, file, stream, camera, chamber, heater, fan, macro, object, job
    }

    static let removedText = "Text removed by the recorder"
    /// The kit uploads under this name, and `expect.upload` checks it.
    static let conformanceFile = "conformance.gcode"

    private var given: [Kind: [String: String]] = [:]

    /// An empty value stays empty: hosts use it for "none".
    mutating func name(_ kind: Kind, for raw: String) -> String {
        if raw.isEmpty { return raw }
        if let known = given[kind]?[raw] { return known }
        let neutral = kind.rawValue + String((given[kind]?.count ?? 0) + 1)
        given[kind, default: [:]][raw] = neutral
        return neutral
    }

    // MARK: Files

    mutating func filePath(_ raw: String) -> String {
        let parts = raw.split(separator: "/").map(String.init)
        guard let last = parts.last else { return raw.isEmpty ? raw : name(.file, for: raw) }
        return (parts.dropLast().map { name(.folder, for: $0) } + [fileName(last)]).joined(separator: "/")
    }

    mutating func folderPath(_ raw: String) -> String {
        raw.split(separator: "/").map { name(.folder, for: String($0)) }.joined(separator: "/")
    }

    private mutating func fileName(_ raw: String) -> String {
        raw == Self.conformanceFile ? raw : name(.file, for: raw) + ".gcode"
    }

    // MARK: Addresses

    /// A webcam address. A relative one stays relative, since the connector resolves it
    /// against the host.
    mutating func webcamAddress(_ raw: String) -> String {
        if raw.isEmpty { return raw }
        return (raw.contains("://") ? "http://webcam.invalid/" : "/webcam/") + name(.stream, for: raw)
    }

    // MARK: Klipper objects

    /// `heater_generic <name>` keeps its type and gets a neutral name; a chamber stays
    /// recognizable as one, because the connector tells it by its name. `nil` for objects
    /// the connector doesn't read.
    mutating func klipperObject(_ raw: String) -> String? {
        if KlipperObjects.base[raw] != nil || raw == KlipperObjects.excludeObject { return raw }
        if raw.wholeMatch(of: /extruder\d{1,2}/) != nil { return raw }
        guard let space = raw.firstIndex(of: " ") else { return nil }
        let type = String(raw[..<space]), own = String(raw[raw.index(after: space)...])
        switch type {
        case "gcode_macro":
            // A leading underscore hides a macro.
            return "\(type) \(own.hasPrefix("_") ? "_" : "")\(name(.macro, for: own))"
        case "heater_generic":
            return "\(type) \(name(KlipperObjects.heaterRole(raw) == .chamber ? .chamber : .heater, for: own))"
        case "fan_generic", "heater_fan", "controller_fan", "temperature_fan":
            return "\(type) \(name(.fan, for: own))"
        default:
            return nil
        }
    }

    // MARK: Text that needs no memory

    /// The version at the start of `raw`, without what a builder may have added (a local
    /// label, a build date, the building computer's name).
    static func version(_ raw: String) -> String {
        guard let match = raw.prefixMatch(of: /v?\d{1,3}(\.(\d{1,2}|x))+((a|b|rc|\.dev|\.post)\d{1,4})?(-\d{1,5}-g[0-9a-f]{7,12})?/) else { return "unknown" }
        return String(match.output.0)
    }

    private static let software = [
        "OctoPrint", "Moonraker", "Klipper", "Virtual Marlin", "Marlin", "Prusa-Firmware-Buddy", "Prusa-Firmware", "Repetier", "RepRapFirmware", "Smoothieware",
    ]

    /// `Marlin 2.1.2.4 (somewhere)` → `Marlin 2.1.2.4`; a name that isn't listed becomes `Firmware`.
    static func softwareName(_ raw: String) -> String {
        guard let name = software.first(where: raw.hasPrefix) else { return "Firmware" }
        let rest = raw.dropFirst(name.count).drop { $0 == " " }
        return rest.isEmpty ? name : "\(name) \(version(String(rest)))"
    }

    /// Free text a host or a person wrote.
    static func message(_ raw: String) -> String {
        raw.isEmpty || raw == "Printer is ready" ? raw : removedText
    }

    /// OctoPrint's words for the printer's state. An error's own text goes; what the
    /// connector reads from the words stays (`OctoPrintConnection.firmwareState`).
    static func octoPrintState(_ raw: String) -> String {
        let known = [
            "Operational", "Starting", "Printing", "Pausing", "Paused", "Resuming", "Finishing", "Cancelling", "Closed", "Offline", "Offline after error",
            "Opening serial connection", "Detecting serial connection", "Connecting", "Error", "Unknown",
        ]
        if raw.isEmpty || known.contains(raw) { return raw }
        let lower = raw.lowercased()
        if lower.contains("error") { return "Error" }
        if lower.hasPrefix("offline") { return "Offline" }
        if lower.contains("connecting") || lower.contains("detecting") || lower.contains("opening") { return "Connecting" }
        return "Unknown"
    }

    /// A console line made only of moves, temperatures and acknowledgments stays;
    /// anything that could hold words doesn't.
    static func consoleLine(_ raw: String) -> String {
        let prefix = [">>> ", "<<< ", "Send: ", "Recv: "].first(where: raw.hasPrefix) ?? ""
        let words = raw.dropFirst(prefix.count).split(separator: " ")
        return words.allSatisfy(isMachineWord) ? raw : prefix + removedText
    }

    private static let harmlessCommands: Set<Substring> = [
        "G0", "G1", "G2", "G3", "G4", "G28", "G29", "G90", "G91", "G92", "M18", "M82", "M83", "M84", "M104", "M105", "M106", "M107", "M109", "M110",
        "M114", "M115", "M140", "M155", "M190", "M220", "M221", "M400", "T0", "T1",
    ]

    private static func isMachineWord(_ word: Substring) -> Bool {
        let withoutChecksum = word.replacing(/\*\d{1,3}$/, with: "")
        if ["ok", "wait", "start"].contains(word) || harmlessCommands.contains(Substring(withoutChecksum)) { return true }
        return withoutChecksum.wholeMatch(of: /N\d{1,8}|[XYZEFSPIJR]-?\d{0,5}(\.\d{0,5})?|[TBCXYZE]\d?:-?\d{1,5}(\.\d{1,3})?\/?|\/?-?\d{1,3}(\.\d{1,2})?|B?@\d?:\d{1,3}/) != nil
    }
}
