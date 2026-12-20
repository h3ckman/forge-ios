// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Foundation
import Testing
@testable import Forge

/// `forge://` links, read (`AppLink`): one test per route, and the malformed ones.
@Suite("App links") struct AppLinkTests {
    private static let printer = UUID(uuidString: "7D3E0F00-DE30-4A11-9C0D-000000000001")!
    private static let location = UUID(uuidString: "2B1C4E8A-5F6D-4C3B-9A7E-0123456789AB")!

    private func link(_ string: String) -> AppLink? {
        URL(string: string).flatMap(AppLink.init)
    }

    @Test func printerTab() {
        #expect(link("forge://printer") == .printerTab)
        #expect(link("forge://printer/") == .printerTab)
    }

    @Test func onePrinter() {
        #expect(link("forge://printer/\(Self.printer.uuidString)") == .printer(Self.printer))
    }

    @Test func projects() {
        #expect(link("forge://projects") == .projects)
    }

    @Test func createCamera() {
        #expect(link("forge://create/camera") == .createCamera)
    }

    @Test func libraryProject() {
        #expect(link("forge://library/project/\(Self.location.uuidString)/Hooks/Rail%20Hook")
                == .libraryProject(location: Self.location, path: "Hooks/Rail Hook"))
    }

    @Test func libraryFolder() {
        #expect(link("forge://library/folder/\(Self.location.uuidString)") == .libraryFolder(location: Self.location, path: nil))
        #expect(link("forge://library/folder/\(Self.location.uuidString)/Hooks") == .libraryFolder(location: Self.location, path: "Hooks"))
    }

    @Test func libraryFile() {
        #expect(link("forge://library/file/\(Self.location.uuidString)/Twisted%20Vase/Twisted%20Vase.stl")
                == .libraryFile(location: Self.location, path: "Twisted Vase/Twisted Vase.stl"))
    }

    @Test func model() {
        #expect(link("forge://model/thingiverse/763622") == .model(CatalogItem.ID(source: "thingiverse", key: "763622")))
    }

    @Test func settings() {
        #expect(link("forge://settings") == .settings(nil))
        #expect(link("forge://settings/printers") == .settings(.printers))
        #expect(link("forge://settings/discover-sources") == .settings(.discoverSources))
        #expect(link("forge://settings/problem-reports") == .settings(.problemReports))
    }

    @Test("Malformed links read as nothing", arguments: [
        "https://thingforge.app/printer",
        "forge://elsewhere",
        "forge://printer/not-a-uuid",
        "forge://printer/7D3E0F00-DE30-4A11-9C0D-000000000001/extra",
        "forge://projects/extra",
        "forge://create/scan",
        "forge://library/project/2B1C4E8A-5F6D-4C3B-9A7E-0123456789AB",
        "forge://library/project/not-a-uuid/Hooks",
        "forge://library/file/2B1C4E8A-5F6D-4C3B-9A7E-0123456789AB",
        "forge://library/file/2B1C4E8A-5F6D-4C3B-9A7E-0123456789AB/../Secrets/key.stl",
        "forge://library/folder/2B1C4E8A-5F6D-4C3B-9A7E-0123456789AB/Hooks/../..",
        "forge://library/shelf/2B1C4E8A-5F6D-4C3B-9A7E-0123456789AB/Hooks",
        "forge://library",
        "forge://model/thingiverse",
        "forge://model/thingiverse/1/2",
        "forge://settings/nowhere",
        "forge://settings/printers/extra",
    ])
    func malformed(_ string: String) {
        #expect(link(string) == nil, "\(string)")
    }
}
