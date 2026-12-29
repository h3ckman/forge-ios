// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Foundation
import PrinterKit

/// A printer while it's being added or edited: what the forms change, checked and turned into
/// the `PrinterRecord` that `PrinterLibrary.save(_:apiKey:)` keeps. The API key travels beside
/// the record, never in it (it goes to the Keychain).
struct PrinterDraft: Equatable {
    var name: String
    var connector: ConnectorID
    var address: String
    var apiKey: String
    /// The look the person picked; nil follows the name.
    var look: PrinterRecord.Look?
    var machine: MachineDefinition
    var hardware: HardwareSnapshot
    /// The record it edits, whose other fields it keeps; nil for a new printer.
    private let original: PrinterRecord?

    /// A new printer reached through `connector`, at `address`.
    init(connector: ConnectorID = .moonraker, address: String = "", name: String = "") {
        self.name = name
        self.connector = connector
        self.address = address
        apiKey = ""
        look = nil
        machine = MachineDefinition()
        hardware = HardwareSnapshot()
        original = nil
    }

    /// A printer found on the network, at the full address its announcement gives.
    init?(found printer: DiscoveredPrinter) {
        guard let connector = printer.connector else { return nil }
        self.init(connector: connector, address: printer.address, name: printer.suggestedName)
    }

    /// A saved printer, with the key the Keychain holds for it.
    init(record: PrinterRecord, apiKey: String) {
        name = record.name
        connector = record.connection.connector
        address = record.connection.address
        self.apiKey = apiKey
        look = record.look
        machine = record.machine
        hardware = record.hardware
        original = record
    }

    /// An empty form: where adding a printer starts.
    static let blank = PrinterDraft()

    var isNew: Bool { original == nil }

    private var trimmedAddress: String { address.trimmingCharacters(in: .whitespaces) }

    /// The host as the address names it, which a printer with no name is called.
    var host: String { (try? PrinterEndpoint(trimmedAddress))?.baseURL.host() ?? trimmedAddress }

    /// Whether the record can be saved: an address that's one, and OctoPrint's key.
    var isValid: Bool {
        !trimmedAddress.isEmpty && (try? PrinterEndpoint(trimmedAddress)) != nil
            && (!PrinterConnectors.needsAPIKey(connector) || !apiKey.isEmpty)
    }

    /// The name it's saved under: the one typed, or the host when that's empty.
    var savedName: String {
        let typed = name.trimmingCharacters(in: .whitespaces)
        return typed.isEmpty ? host : typed
    }

    /// Its look: the person's picks over the one its name suggests.
    var touch: PersonalTouch {
        PersonalTouch(look: look, name: savedName.isEmpty ? String(localized: "Printer") : savedName)
    }

    /// Whether the look follows the name. Turning it off keeps the look the printer has now.
    var followsName: Bool {
        get { look == nil }
        set { look = newValue ? nil : (look ?? touch.look) }
    }

    /// The color picked, or nil for the name's. Choosing the name's color gives the whole look back to the name.
    var color: IdentityColor? {
        get { look?.color.flatMap(IdentityColor.init(rawValue:)) }
        set { look = newValue.map { touch.recolored($0).look } }
    }

    /// Takes a look the person picked. The look the name suggests, set while the look follows the
    /// name, keeps it following, as the identity editor sets it whenever the name changes.
    mutating func pick(_ picked: PersonalTouch) {
        if look == nil, picked == .suggested(for: name) || picked == touch { return }
        look = picked.look
    }

    // MARK: Machine

    /// One side of the build volume in millimeters; nil when it isn't set.
    func buildVolume(_ axis: WritableKeyPath<BuildVolume, Double>) -> Double? {
        guard let side = machine.buildVolume?[keyPath: axis], side != 0 else { return nil }
        return side
    }

    /// Sets one side of the build volume. With every side zero or empty, the volume is cleared.
    mutating func setBuildVolume(_ axis: WritableKeyPath<BuildVolume, Double>, _ millimeters: Double?) {
        var volume = machine.buildVolume ?? BuildVolume(x: 0, y: 0, z: 0)
        volume[keyPath: axis] = millimeters ?? 0
        machine.buildVolume = volume.x == 0 && volume.y == 0 && volume.z == 0 ? nil : volume
    }

    /// Fills the machine's empty fields from what the printer reported; what's set stays.
    mutating func propose(from identity: PrinterIdentity) {
        machine = machine.filling(from: .proposed(from: identity))
    }

    // MARK: Saving

    /// Whether anything a person can see differs from `other`.
    func differs(from other: PrinterDraft) -> Bool {
        name != other.name || connector != other.connector || address != other.address || apiKey != other.apiKey
            || look != other.look || machine != other.machine || hardware != other.hardware
    }

    /// The record to save, under `id`. The hardware is stamped as updated when it changed, and
    /// what the forms don't show (when the credentials changed) is kept. The printer chosen for
    /// slicing goes when the model or the nozzle changed: it was chosen for those. Else it's
    /// `profile`, and `otherProfiles` for the other slicers, since a plate in another window may have
    /// changed it while the form was open.
    func record(id: UUID, profile: String? = nil, otherProfiles: [String: String]? = nil, now: Date = .now) -> PrinterRecord {
        var record = original ?? PrinterRecord(id: id, name: "", connection: .init(connector: connector, address: ""))
        record.id = id
        record.name = savedName
        record.connection.connector = connector
        record.connection.address = trimmedAddress
        record.machine = machine
        record.hardware = hardware
        record.machine.profile = profile ?? machine.profile
        record.machine.otherProfiles = otherProfiles ?? machine.otherProfiles
        if let original, machine.model != original.machine.model || hardware.nozzleDiameter != original.hardware.nozzleDiameter {
            record.machine.profile = nil
            record.machine.otherProfiles = nil
        }
        if hardware != (original?.hardware ?? HardwareSnapshot()) { record.hardware.updated = now }
        record.look = look
        return record
    }

    /// The key to save with the record: OctoPrint's, or nil where the connector has none.
    var savedAPIKey: String? { PrinterConnectors.needsAPIKey(connector) ? apiKey : nil }
}
