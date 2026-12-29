// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
import PrinterKit

@Suite("Printer records")
struct RecordsTests {
    private func record(_ name: String, _ connector: ConnectorID = .moonraker, _ address: String = "printer.local") -> PrinterRecord {
        PrinterRecord(name: name, connection: .init(connector: connector, address: address))
    }

    @Test("The first saved printer is selected; removing it selects the next")
    func selection() {
        var list = PrinterRecords()
        #expect(list.selected == nil)
        let a = record("A"), b = record("B", .octoPrint, "octopi.local")
        list.save(a)
        list.save(b)
        #expect(list.selected?.id == a.id)
        list.select(b.id)
        #expect(list.selected?.id == b.id)
        list.remove(b.id)
        #expect(list.selected?.id == a.id)
        list.select(UUID())   // unknown: ignored
        #expect(list.selected?.id == a.id)
        list.select(nil)      // none: the Printer tab offers export only
        #expect(list.selected == nil)
        #expect(list.records.count == 1)
    }

    @Test("Saving with the same id replaces the printer")
    func replace() {
        var list = PrinterRecords()
        var a = record("A")
        list.save(a)
        a.name = "Renamed"
        a.hardware.nozzleDiameter = 0.6
        list.save(a)
        #expect(list.records.count == 1)
        #expect(list.selected?.name == "Renamed")
        #expect(list.selected?.hardware.nozzleDiameter == 0.6)
    }

    @Test("Records round-trip through JSON")
    func roundTrip() throws {
        var list = PrinterRecords()
        var a = record("Ender")
        a.machine = MachineDefinition(model: "Ender-3", buildVolume: BuildVolume(x: 220, y: 220, z: 250), gcodeFlavor: "klipper")
        a.hardware = HardwareSnapshot(nozzleDiameter: 0.4, loadedMaterial: "PLA", updated: Date(timeIntervalSince1970: 1_765_000_000))
        list.save(a)
        list.save(record("Octo", .octoPrint, "octopi.local"))
        list.credentialsChanged(for: a.id, at: Date(timeIntervalSince1970: 1_765_000_100))
        let data = try list.encoded()
        let back = try PrinterRecords.decoded(from: data)
        #expect(back == list)
        #expect(String(decoding: data, as: UTF8.self).contains("\"connector\":\"moonraker\""), "connector ids are stored as plain strings")
    }

    @Test("Each slicer's profile round-trips, and records saved before there were several still read")
    func slicerProfiles() throws {
        var list = PrinterRecords()
        var a = record("Core")
        a.machine = MachineDefinition(model: "CORE One", profile: "One", otherProfiles: ["prusaslicer": "Another"])
        list.save(a)
        let data = try list.encoded()
        #expect(try PrinterRecords.decoded(from: data) == list)

        let older = String(decoding: data, as: UTF8.self).replacing(/"otherProfiles"\s*:\s*\{[^}]*\},?/, with: "")
        #expect(!older.contains("prusaslicer"))
        let back = try PrinterRecords.decoded(from: Data(older.utf8))
        #expect(back.selected?.machine.profile == "One")
        #expect(back.selected?.machine.otherProfiles == nil)
    }

    @Test("A printer's look round-trips, and records saved before it had one still read")
    func look() throws {
        var list = PrinterRecords()
        var a = record("Ender")
        a.look = PrinterRecord.Look(color: "orange", symbol: "printer.fill", hero: "art")
        list.save(a)
        list.save(record("Plain"))
        let back = try PrinterRecords.decoded(from: list.encoded())
        #expect(back == list)
        #expect(back.records[0].look?.color == "orange")
        #expect(back.records[1].look == nil)

        let saved = #"{"version":1,"records":[{"id":"6E1F2C4A-0000-4000-8000-000000000001","name":"Old","connection":{"connector":"moonraker","address":"old.local"},"machine":{},"hardware":{}}]}"#
        let old = try PrinterRecords.decoded(from: Data(saved.utf8))
        #expect(old.records.first?.name == "Old")
        #expect(old.records.first?.look == nil)
    }

    @Test("A changed key makes the connection different, so the app reconnects")
    func credentialsChange() {
        var list = PrinterRecords()
        let a = record("Octo", .octoPrint, "octopi.local")
        list.save(a)
        let before = list.selected!.connection
        list.credentialsChanged(for: a.id)
        #expect(list.selected!.connection != before)
        #expect(list.selected!.connection.address == before.address)
    }

    @Test("The single saved printer from before records migrates", arguments: [
        ("", "forge-pi.local", ConnectorID.moonraker),
        ("moonraker", "forge-pi.local", .moonraker),
        ("octoprint", "octopi.local", .octoPrint),
    ])
    func migration(_ connector: String, _ address: String, _ expected: ConnectorID) throws {
        let list = try #require(PrinterRecords.migrating(legacyConnector: connector, legacyAddress: address, name: "Printer"))
        #expect(list.records.count == 1)
        #expect(list.selected?.connection == .init(connector: expected, address: address))
        #expect(list.selected?.name == "Printer")
    }

    @Test("Nothing saved, or export, migrates to no printer")
    func migrationNothing() {
        #expect(PrinterRecords.migrating(legacyConnector: "", legacyAddress: "", name: "Printer") == nil)
        #expect(PrinterRecords.migrating(legacyConnector: "export", legacyAddress: "", name: "Printer") == nil)
        #expect(PrinterRecords.migrating(legacyConnector: "moonraker", legacyAddress: "  ", name: "Printer") == nil)
    }

    @Test("What the connection reports fills only empty machine fields")
    func propose() {
        var list = PrinterRecords()
        var a = record("Ender")
        a.machine.model = "Ender-3 Pro"
        list.save(a)
        let identity = PrinterIdentity(connector: .moonraker, printerModel: "Generic", firmware: "Klipper v0.12.0", buildVolume: BuildVolume(x: 240, y: 240, z: 250))
        let changed = list.propose(.proposed(from: identity), for: a.id)
        #expect(changed)
        #expect(list.selected?.machine.model == "Ender-3 Pro", "the person's model wins")
        #expect(list.selected?.machine.buildVolume == BuildVolume(x: 240, y: 240, z: 250))
        #expect(list.selected?.machine.gcodeFlavor == "klipper")
        let again = list.propose(.proposed(from: identity), for: a.id)
        #expect(!again, "nothing new the second time")
    }

    @Test("Moonraker reports the bed from the toolhead's axis limits")
    func moonrakerBuildVolume() async throws {
        let server = try MockMoonraker()
        await server.setReply("printer.objects.subscribe", .result(try fixture("subscribe_snapshot").with(toolhead: [
            "axis_minimum": [-5, -5, 0, 0], "axis_maximum": [235, 235, 250, 0],
        ])))
        let host = try makeHost(server: server)
        try await host.connect()
        let identity = await host.identity
        #expect(identity.buildVolume == BuildVolume(x: 240, y: 240, z: 250))
        await host.disconnect()
    }
}

private extension JSONValue {
    /// The subscribe result with extra `toolhead` fields.
    func with(toolhead extra: [String: JSONValue]) -> JSONValue {
        guard case .object(var result) = self, case .object(var status)? = result["status"] else { return self }
        var toolhead = status["toolhead"]?.objectValue ?? [:]
        for (key, value) in extra { toolhead[key] = value }
        status["toolhead"] = .object(toolhead)
        result["status"] = .object(status)
        return .object(result)
    }
}
