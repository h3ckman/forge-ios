// SPDX-License-Identifier: AGPL-3.0-only
import Testing
import PrinterKit
@testable import Forge

@Suite("Printer settings")
struct PrinterSettingsTests {
    /// Saved addresses read as a host or IP: no scheme, path, interface scope or usual port.
    @Test func displayAddress() {
        #expect(PrinterConnectors.displayAddress("http://192.0.2.10%en0:7125") == "192.0.2.10")
        #expect(PrinterConnectors.displayAddress("http://192.0.2.10:7126/printer") == "192.0.2.10:7126")
        #expect(PrinterConnectors.displayAddress("http://[fe80::1%en0]:7125") == "fe80::1")
        #expect(PrinterConnectors.displayAddress("http://[fe80::1]:8080") == "[fe80::1]:8080")
        #expect(PrinterConnectors.displayAddress("forge-pi.local") == "forge-pi.local")
        #expect(PrinterConnectors.displayAddress(" octopi.local:80 ") == "octopi.local")
    }

    /// Adding by hand offers exactly the connectors Forge can talk to.
    @Test func offeredConnectorsAreTheOnesForgeTalksTo() {
        #expect(PrinterConnectors.offered == [.moonraker, .octoPrint])
    }
}
