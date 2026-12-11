// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
import PrinterKit

@Suite("Printer discovery")
struct DiscoveryTests {
    @Test("Browsed service types")
    func types() {
        #expect(PrinterService.bonjourTypes == ["_moonraker._tcp", "_octoprint._tcp", "_prusalink._tcp"])
        #expect(PrinterService.moonraker.connector == .moonraker)
        #expect(PrinterService.octoPrint.connector == .octoPrint)
        #expect(PrinterService.prusaLink.connector == nil, "no PrusaLink connector yet")
    }

    @Test("PrusaLink's legacy _octoprint._tcp announcement doesn't make it an OctoPrint")
    func prusaLinkOutranksOctoPrint() {
        let printers = DiscoveredPrinter.merge([
            ServiceAnnouncement(name: "PrusaLink at mk3", service: .octoPrint, host: "192.0.2.20", port: 80, txt: ["path": "/"]),
            ServiceAnnouncement(name: "PrusaLink at mk3", service: .prusaLink, host: "192.0.2.20", port: 80, txt: ["path": "/"]),
        ])
        #expect(printers.count == 1)
        #expect(printers.first?.service == .prusaLink)
        #expect(printers.first?.connector == nil)
        #expect(printers.first?.suggestedName == "mk3")
    }

    @Test("One printer per host and port; different ports stay apart")
    func merge() {
        let printers = DiscoveredPrinter.merge([
            ServiceAnnouncement(name: "Moonraker @ forge-pi", service: .moonraker, host: "192.0.2.10", port: 7125, txt: ["route_prefix": "", "version": "v0.9.3"]),
            ServiceAnnouncement(name: "OctoPrint instance on octopi", service: .octoPrint, host: "192.0.2.11", port: 80, txt: ["path": "/octoprint/", "version": "1.11.2"]),
            ServiceAnnouncement(name: "Moonraker-1a2b3c4d @ second", service: .moonraker, host: "192.0.2.10", port: 7126),
        ])
        #expect(printers.map(\.suggestedName) == ["forge-pi", "octopi", "second"])
        let moonraker = printers[0], octoPrint = printers[1]
        #expect(moonraker.address == "http://192.0.2.10:7125")
        #expect(moonraker.version == "v0.9.3")
        #expect(octoPrint.address == "http://192.0.2.11:80/octoprint")
        #expect(octoPrint.connector == .octoPrint)
    }

    @Test("Addresses work with PrinterEndpoint, IPv6 included")
    func addresses() throws {
        let v6 = DiscoveredPrinter(name: "Moonraker @ pi", service: .moonraker, host: "fe80::1", port: 7125)
        #expect(v6.address == "http://[fe80::1]:7125")
        let endpoint = try PrinterEndpoint(v6.address)
        #expect(endpoint.baseURL.port == 7125)

        let prefixed = DiscoveredPrinter.merge([ServiceAnnouncement(name: "Moonraker @ pi", service: .moonraker, host: "pi.local", port: 7125, txt: ["route_prefix": "printer/"])])
        #expect(prefixed.first?.address == "http://pi.local:7125/printer")
        #expect(try PrinterEndpoint(prefixed.first!.address).httpURL(path: "/server/info").absoluteString == "http://pi.local:7125/printer/server/info")
    }

    @Test("Interface scopes stay out of hosts and addresses")
    func scopes() throws {
        #expect(DiscoveredPrinter.plainHost("192.0.2.10%en0") == "192.0.2.10")
        #expect(DiscoveredPrinter.plainHost("[fe80::1%en0]") == "fe80::1")
        #expect(DiscoveredPrinter.plainHost("forge-pi.local") == "forge-pi.local")
        let printers = DiscoveredPrinter.merge([
            ServiceAnnouncement(name: "Moonraker @ pi", service: .moonraker, host: "192.0.2.10%en0", port: 7125),
            ServiceAnnouncement(name: "Moonraker @ pi", service: .moonraker, host: "192.0.2.10", port: 7125),
        ])
        #expect(printers.count == 1)
        #expect(printers.first?.host == "192.0.2.10")
        #expect(printers.first?.address == "http://192.0.2.10:7125")
        #expect(try PrinterEndpoint(printers.first!.address).baseURL.host() == "192.0.2.10")
    }

    @Test("A browser without access reporting still sends updates")
    func defaultUpdates() async {
        struct Fixed: PrinterDiscovery {
            func printers() -> AsyncStream<[DiscoveredPrinter]> {
                AsyncStream { $0.yield([DiscoveredPrinter(name: "pi", service: .moonraker, host: "192.0.2.10", port: 7125)]); $0.finish() }
            }
        }
        var updates: [DiscoveryUpdate] = []
        for await update in Fixed().updates() { updates.append(update) }
        #expect(updates.map(\.printers.count) == [1])
        #expect(updates.first?.access == .unknown)
    }
}
