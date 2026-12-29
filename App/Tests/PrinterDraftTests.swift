// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Foundation
import PrinterKit
import Testing
@testable import Forge

@Suite("Printer draft")
struct PrinterDraftTests {
    /// The save rules: an address that parses, and OctoPrint's key.
    @Test func validityPerConnector() {
        #expect(!PrinterDraft.blank.isValid, "no address")
        #expect(PrinterDraft(connector: .moonraker, address: "forge-pi.local").isValid)
        #expect(!PrinterDraft(connector: .moonraker, address: "   ").isValid)

        var octo = PrinterDraft(connector: .octoPrint, address: "octopi.local")
        #expect(!octo.isValid, "OctoPrint needs its key")
        octo.apiKey = "key"
        #expect(octo.isValid)
    }

    @Test func anEmptyNameFallsBackToTheHost() {
        let draft = PrinterDraft(connector: .moonraker, address: " http://192.0.2.10:7125 ", name: "  ")
        let record = draft.record(id: UUID())
        #expect(record.name == "192.0.2.10")
        #expect(record.connection.address == "http://192.0.2.10:7125", "the address is saved trimmed")

        let named = PrinterDraft(connector: .moonraker, address: "forge-pi.local", name: " Workshop ")
        #expect(named.record(id: UUID()).name == "Workshop")
    }

    @Test func aFoundPrinterKeepsItsFullAddress() throws {
        let found = DiscoveredPrinter(name: "OctoPrint instance on octopi", service: .octoPrint, host: "192.0.2.11", port: 5000, path: "/octo")
        let draft = try #require(PrinterDraft(found: found))
        #expect(draft.address == "http://192.0.2.11:5000/octo")
        #expect(draft.connector == .octoPrint)
        #expect(draft.name == "octopi")
        #expect(PrinterDraft(found: DiscoveredPrinter(name: "PrusaLink at mini", service: .prusaLink, host: "192.0.2.12", port: 80)) == nil,
                "no connector, no draft")
    }

    @Test func aFoundPrinterAlreadySavedIsMarked() {
        let found = DiscoveredPrinter(name: "Moonraker @ forge-pi", service: .moonraker, host: "192.0.2.10", port: 7125)
        let saved = PrinterRecord(name: "Workshop", connection: .init(connector: .moonraker, address: "192.0.2.10"))
        let other = PrinterRecord(name: "Garage", connection: .init(connector: .moonraker, address: "192.0.2.20"))
        #expect(found.isSaved(in: [other, saved]))
        #expect(!found.isSaved(in: [other]))
    }

    /// A look picked in the form reaches the record and comes back from it; no pick saves none.
    @Test func lookRoundTrip() {
        var draft = PrinterDraft(connector: .moonraker, address: "forge-pi.local", name: "Workshop")
        #expect(draft.record(id: UUID()).look == nil, "an untouched look follows the name")

        draft.color = .teal
        let picked = draft.touch
        let record = draft.record(id: UUID())
        #expect(record.touch == picked)
        #expect(PrinterDraft(record: record, apiKey: "").touch == picked)

        draft.color = nil
        #expect(draft.followsName)
        #expect(draft.touch == .suggested(for: "Workshop"))
    }

    /// The identity editor sets the name's look whenever the name changes while it follows it;
    /// that keeps it following, and any other pick doesn't.
    @Test func theEditorsNameLookKeepsFollowing() {
        var draft = PrinterDraft(connector: .moonraker, address: "forge-pi.local", name: "Work")
        draft.name = "Workshop"
        draft.pick(.suggested(for: "Workshop"))
        #expect(draft.followsName)

        draft.followsName = false
        draft.pick(PersonalTouch.suggested(for: "Workshop").withSymbol("cube.fill"))
        #expect(!draft.followsName)
        #expect(draft.touch.symbol == "cube.fill")

        draft.followsName = true
        draft.pick(.suggested(for: "Workshop"))
        #expect(draft.followsName, "Use Look from Name")
    }

    /// Every side empty or zero clears the build volume.
    @Test func machineClearingRule() {
        var draft = PrinterDraft(connector: .moonraker, address: "forge-pi.local")
        draft.setBuildVolume(\.x, 235)
        #expect(draft.machine.buildVolume == BuildVolume(x: 235, y: 0, z: 0))
        #expect(draft.buildVolume(\.y) == nil, "a zero side reads as not set")
        draft.setBuildVolume(\.z, 250)
        draft.setBuildVolume(\.x, nil)
        #expect(draft.machine.buildVolume == BuildVolume(x: 0, y: 0, z: 250))
        draft.setBuildVolume(\.z, 0)
        #expect(draft.machine.buildVolume == nil)
    }

    /// What the printer reports fills only what's empty.
    @Test func aTestFillsTheEmptyMachineFields() {
        var draft = PrinterDraft(connector: .moonraker, address: "forge-pi.local")
        draft.machine.model = "My Ender"
        draft.propose(from: PrinterIdentity(connector: .moonraker, printerModel: "Ender-3 Pro", firmware: "Klipper v0.12.0",
                                            buildVolume: BuildVolume(x: 235, y: 235, z: 250)))
        #expect(draft.machine.model == "My Ender")
        #expect(draft.machine.buildVolume == BuildVolume(x: 235, y: 235, z: 250))
        #expect(draft.machine.gcodeFlavor == "klipper")
    }

    /// An edit keeps what the form doesn't show, and stamps the hardware only when it changed.
    @Test func savingAnExistingPrinter() {
        let changed = Date(timeIntervalSince1970: 1_765_000_000)
        let now = Date(timeIntervalSince1970: 1_766_000_000)
        let record = PrinterRecord(name: "Workshop", connection: .init(connector: .moonraker, address: "forge-pi.local", credentialsChanged: changed),
                                   machine: MachineDefinition(model: "Ender-3", profile: "engine-profile"),
                                   hardware: HardwareSnapshot(nozzleDiameter: 0.4))
        var draft = PrinterDraft(record: record, apiKey: "")
        #expect(!draft.isNew)
        #expect(!draft.differs(from: PrinterDraft(record: record, apiKey: "")))

        var saved = draft.record(id: record.id, now: now)
        #expect(saved == record, "nothing changed, nothing stamped")

        draft.hardware.nozzleDiameter = 0.6
        #expect(draft.differs(from: PrinterDraft(record: record, apiKey: "")))
        saved = draft.record(id: record.id, now: now)
        #expect(saved.hardware.updated == now)
        #expect(saved.connection.credentialsChanged == changed)
    }

    /// A plate in another window can choose while the settings are open: saving them keeps that.
    @Test func keepsAPrinterChosenForSlicingMeanwhile() {
        let record = PrinterRecord(name: "Workshop", connection: .init(connector: .moonraker, address: "forge-pi.local"),
                                   machine: MachineDefinition(model: "CORE One"))
        var draft = PrinterDraft(record: record, apiKey: "")
        draft.name = "Garage"
        #expect(draft.record(id: record.id, profile: "Creality K1 (0.4 nozzle)").machine.profile == "Creality K1 (0.4 nozzle)")
        draft.machine.model = "MK4S"
        #expect(draft.record(id: record.id, profile: "Creality K1 (0.4 nozzle)").machine.profile == nil)
    }

    @Test("Every slicer's choice is kept with the rest, and goes with the model")
    func otherSlicersChoices() {
        let record = PrinterRecord(name: "Workshop", connection: .init(connector: .moonraker, address: "forge-pi.local"),
                                   machine: MachineDefinition(model: "CORE One"))
        let chosen = ["prusaslicer": "Prusa CORE One 0.4"]
        var draft = PrinterDraft(record: record, apiKey: "")
        draft.name = "Garage"
        #expect(draft.record(id: record.id, otherProfiles: chosen).machine.otherProfiles == chosen)
        draft.machine.model = "MK4S"
        #expect(draft.record(id: record.id, otherProfiles: chosen).machine.otherProfiles == nil)
    }

    /// The printer chosen for slicing was chosen for this model and nozzle: with another, the plate
    /// asks again.
    @Test func anotherModelOrNozzleForgetsThePrinterChosenForSlicing() {
        let record = PrinterRecord(name: "Workshop", connection: .init(connector: .moonraker, address: "forge-pi.local"),
                                   machine: MachineDefinition(model: "CORE One", profile: "Creality K1 (0.4 nozzle)"),
                                   hardware: HardwareSnapshot(nozzleDiameter: 0.4))
        func profile(after change: (inout PrinterDraft) -> Void) -> String? {
            var draft = PrinterDraft(record: record, apiKey: "")
            change(&draft)
            return draft.record(id: record.id).machine.profile
        }
        #expect(profile { $0.hardware.nozzleDiameter = 0.6 } == nil)
        #expect(profile { $0.machine.model = "MK4S" } == nil)
        #expect(profile { $0.name = "Garage"; $0.hardware.loadedMaterial = "PETG" } == "Creality K1 (0.4 nozzle)")
    }

    @Test func onlyOctoPrintSavesAKey() {
        var octo = PrinterDraft(connector: .octoPrint, address: "octopi.local")
        octo.apiKey = "key"
        #expect(octo.savedAPIKey == "key")
        var moonraker = PrinterDraft(connector: .moonraker, address: "forge-pi.local")
        moonraker.apiKey = "stale"
        #expect(moonraker.savedAPIKey == nil)
    }
}
