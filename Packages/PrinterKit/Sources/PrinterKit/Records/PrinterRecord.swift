// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A saved printer (forge D-39). It joins three things: the **machine definition** (what
/// the printer is, for slicing), the **connection** (how Forge reaches it; secrets stay in
/// the platform's keychain, never in the record), and the **hardware snapshot** (the
/// parts that change between prints and decide whether a slice fits). Plain `Codable`
/// values, so every platform stores them the same way.
public struct PrinterRecord: Sendable, Hashable, Codable, Identifiable {
    public var id: UUID
    /// What the person calls it: "Ender", "Workshop MK4".
    public var name: String
    public var connection: Connection
    public var machine: MachineDefinition
    public var hardware: HardwareSnapshot
    /// The look the person picked for it. Nil until they pick one; apps then give the printer
    /// a look worked out from its name.
    public var look: Look?

    public init(
        id: UUID = UUID(), name: String, connection: Connection,
        machine: MachineDefinition = MachineDefinition(), hardware: HardwareSnapshot = HardwareSnapshot(),
        look: Look? = nil
    ) {
        self.id = id
        self.name = name
        self.connection = connection
        self.machine = machine
        self.hardware = hardware
        self.look = look
    }

    /// How the printer looks in the app: its identity, never the app's accent. Plain names, so
    /// each platform maps them to its own colors and symbols, and an app that doesn't know a
    /// name falls back to the look from the printer's name instead of failing to read it.
    public struct Look: Sendable, Hashable, Codable {
        /// A color from the app's identity palette, such as `"orange"`.
        public var color: String?
        /// A symbol's name, such as `"printer.fill"`.
        public var symbol: String?
        /// What fills its hero: `"art"`, `"color"` or `"photo"` (the photo itself stays in the
        /// app's own storage, by the printer's id).
        public var hero: String?

        public init(color: String? = nil, symbol: String? = nil, hero: String? = nil) {
            self.color = color
            self.symbol = symbol
            self.hero = hero
        }
    }

    /// How Forge reaches the printer.
    public struct Connection: Sendable, Hashable, Codable {
        public var connector: ConnectorID
        /// Host name, IP address, or URL (`PrinterEndpoint` reads all of them); empty for export.
        public var address: String
        /// When the credentials kept outside the record last changed. A new value makes the
        /// connection compare unequal, which is how the app knows to reconnect with them.
        public var credentialsChanged: Date?

        public init(connector: ConnectorID, address: String, credentialsChanged: Date? = nil) {
            self.connector = connector
            self.address = address
            self.credentialsChanged = credentialsChanged
        }
    }
}

/// Build volume in millimetres.
public struct BuildVolume: Sendable, Hashable, Codable {
    public var x: Double
    public var y: Double
    public var z: Double

    public init(x: Double, y: Double, z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }

    /// True when a footprint of `width` × `depth` fits on the bed, with `tolerance` mm to spare.
    public func fits(width: Double, depth: Double, tolerance: Double = 0.5) -> Bool {
        width <= x + tolerance && depth <= y + tolerance
    }
}

/// What the printer is, for slicing: from the engine's printer profile, or proposed from
/// what the connection reports and confirmed by the person.
public struct MachineDefinition: Sendable, Hashable, Codable {
    /// The model as people name it: "Ender-3 V2", "MK4".
    public var model: String?
    /// The slicing engine's printer profile, by its name; an older record may hold the engine's own
    /// id for it. Nil until a person has to choose one, because the engine can't tell from `model`.
    public var profile: String?
    /// The same for the other slicing engines, by engine id: each names its profiles its own way.
    /// Nil in an older record.
    public var otherProfiles: [String: String]?
    public var buildVolume: BuildVolume?
    /// As the firmware names it: "cartesian", "corexy", "delta".
    public var kinematics: String?
    /// The G-code dialect the printer expects: "klipper", "marlin", "reprap".
    public var gcodeFlavor: String?

    public init(model: String? = nil, profile: String? = nil, otherProfiles: [String: String]? = nil, buildVolume: BuildVolume? = nil,
                kinematics: String? = nil, gcodeFlavor: String? = nil) {
        self.model = model
        self.profile = profile
        self.otherProfiles = otherProfiles
        self.buildVolume = buildVolume
        self.kinematics = kinematics
        self.gcodeFlavor = gcodeFlavor
    }

    /// What a connection reports, as a starting point for the person to confirm.
    public static func proposed(from identity: PrinterIdentity) -> MachineDefinition {
        var machine = MachineDefinition(model: identity.printerModel, buildVolume: identity.buildVolume)
        if let firmware = identity.firmware?.lowercased() {
            if firmware.hasPrefix("klipper") { machine.gcodeFlavor = "klipper" }
            else if firmware.hasPrefix("marlin") { machine.gcodeFlavor = "marlin" }
            else if firmware.hasPrefix("reprap") { machine.gcodeFlavor = "reprap" }
        }
        return machine
    }

    /// This definition with its empty fields taken from `other`; fields already set win.
    public func filling(from other: MachineDefinition) -> MachineDefinition {
        MachineDefinition(
            model: model ?? other.model,
            profile: profile ?? other.profile,
            otherProfiles: otherProfiles ?? other.otherProfiles,
            buildVolume: buildVolume ?? other.buildVolume,
            kinematics: kinematics ?? other.kinematics,
            gcodeFlavor: gcodeFlavor ?? other.gcodeFlavor
        )
    }
}

/// The parts of a printer that change between prints. The preflight checks a print against
/// it, and each slice records it (`hardware.md`, forge `docs/architecture.md`).
public struct HardwareSnapshot: Sendable, Hashable, Codable {
    /// Millimetres.
    public var nozzleDiameter: Double?
    /// "brass", "hardened steel".
    public var nozzleMaterial: String?
    /// The material loaded now: "PLA", "PETG".
    public var loadedMaterial: String?
    /// "textured PEI", "smooth PEI", "glass".
    public var buildPlate: String?
    /// When the person last said this is what's on the printer.
    public var updated: Date?

    public init(nozzleDiameter: Double? = nil, nozzleMaterial: String? = nil, loadedMaterial: String? = nil, buildPlate: String? = nil, updated: Date? = nil) {
        self.nozzleDiameter = nozzleDiameter
        self.nozzleMaterial = nozzleMaterial
        self.loadedMaterial = loadedMaterial
        self.buildPlate = buildPlate
        self.updated = updated
    }

    public var isEmpty: Bool { nozzleDiameter == nil && nozzleMaterial == nil && loadedMaterial == nil && buildPlate == nil }
}

/// Every saved printer and which one the Printer tab shows.
public struct PrinterRecords: Sendable, Hashable, Codable {
    public static let currentVersion = 1

    public var version: Int
    public private(set) var records: [PrinterRecord]
    /// The printer the Printer tab shows; `nil` means none, and the tab offers export only.
    public private(set) var selectedID: UUID?

    public init(records: [PrinterRecord] = [], selectedID: UUID? = nil) {
        self.version = Self.currentVersion
        self.records = records
        self.selectedID = selectedID.flatMap { id in records.contains { $0.id == id } ? id : nil } ?? records.first?.id
    }

    public var selected: PrinterRecord? { selectedID.flatMap(record) }

    public func record(_ id: UUID) -> PrinterRecord? { records.first { $0.id == id } }

    /// Adds a printer, or replaces the one with the same id. The first printer becomes the selected one.
    public mutating func save(_ record: PrinterRecord) {
        if let index = records.firstIndex(where: { $0.id == record.id }) {
            records[index] = record
        } else {
            records.append(record)
        }
        if selectedID == nil { selectedID = record.id }
    }

    /// Removes a printer. When it was the selected one, the next saved printer (if any) takes over.
    public mutating func remove(_ id: UUID) {
        records.removeAll { $0.id == id }
        if selectedID == id { selectedID = records.first?.id }
    }

    public mutating func select(_ id: UUID?) {
        guard let id else { selectedID = nil; return }
        guard records.contains(where: { $0.id == id }) else { return }
        selectedID = id
    }

    /// Records that the printer's credentials changed (`Connection.credentialsChanged`).
    public mutating func credentialsChanged(for id: UUID, at date: Date = Date()) {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        records[index].connection.credentialsChanged = date
    }

    /// Fills the printer's empty machine fields from what its connection reports.
    /// Returns true when something changed.
    @discardableResult
    public mutating func propose(_ machine: MachineDefinition, for id: UUID) -> Bool {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return false }
        let filled = records[index].machine.filling(from: machine)
        guard filled != records[index].machine else { return false }
        records[index].machine = filled
        return true
    }

    // MARK: - Storage

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    public static func decoded(from data: Data) throws -> PrinterRecords {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(PrinterRecords.self, from: data)
    }

    /// The single printer an app saved before records existed (a connector id and an
    /// address), as a list of one. An address with no connector id is a Moonraker printer;
    /// a saved export choice, or nothing saved, has no printer to carry over.
    public static func migrating(legacyConnector: String, legacyAddress: String, name: String) -> PrinterRecords? {
        let address = legacyAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        let connector = legacyConnector.isEmpty ? ConnectorID.moonraker : ConnectorID(legacyConnector)
        guard connector != .export, !address.isEmpty else { return nil }
        let record = PrinterRecord(name: name, connection: .init(connector: connector, address: address))
        return PrinterRecords(records: [record], selectedID: record.id)
    }
}
