// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import GCodeKit
import ProjectFormat
import ProjectStore
import Testing
@testable import Forge

/// Get Info's Information rows (the L2 spec): every fact today's Get Info gives is there, in
/// the glossary's words, and G-code's metadata waits redacted rather than jumping in.
@Suite("Library Get Info facts") struct LibraryInfoFactsTests {
    static let root = URL(fileURLWithPath: "/Library Facts/3d Printing", isDirectory: true)

    static func file(_ path: String, _ kind: ProjectFile.Kind, folder: String = "", inCloud: Bool = false) -> ProjectFile {
        ProjectFile(url: root.appendingPathComponent(path), kind: kind, folder: folder, size: 2_048,
                    modified: Date(timeIntervalSinceReferenceDate: 86_400), isInCloudOnly: inCloud)
    }

    private func ids(_ facts: LibraryInfoFacts) -> [String] { facts.facts.map(\.id) }
    private func value(_ id: String, in facts: LibraryInfoFacts) -> String? { facts.facts.first { $0.id == id }?.value }

    @Test func folderSaysWhatItHoldsAndWhere() {
        let minis = ProjectGroup(url: Self.root.appendingPathComponent("Minis"), name: "Minis", groups: [], projects: [],
                                 files: [Self.file("Minis/a.stl", .model), Self.file("Minis/b.stl", .model)])
        let facts = LibraryInfoFacts(item: .folder(minis), details: nil, metadata: nil, place: "iCloud Drive › 3d Printing", timeZone: .gmt)
        #expect(ids(facts) == ["kind", "contains", "modified", "where"])
        #expect(value("kind", in: facts) == "Folder")
        #expect(value("contains", in: facts) == "2 items")
        #expect(value("where", in: facts) == "iCloud Drive › 3d Printing")
    }

    @Test func projectCountsModelsAndGCodeNotPrints() {
        let project = Project(url: Self.root.appendingPathComponent("Dragon"), name: "Dragon",
                              files: [Self.file("Dragon/dragon.stl", .model), Self.file("Dragon/dragon.gcode", .gcode)], isForgeProject: false)
        var details = ProjectDetails()
        details.created = Date(timeIntervalSinceReferenceDate: 0)
        let facts = LibraryInfoFacts(item: .project(project), details: details, metadata: nil, place: "On My iPhone › Thingforge", timeZone: .gmt)
        #expect(ids(facts) == ["kind", "models", "gcode", "size", "created", "modified", "where"])
        #expect(value("models", in: facts) == "1")
        #expect(value("gcode", in: facts) == "1")
        #expect(!facts.facts.contains { String(localized: $0.label) == "Prints" })
    }

    @Test func datesReadInTheGivenTimeZone() {
        let project = Project(url: Self.root.appendingPathComponent("Dragon"), name: "Dragon",
                              files: [Self.file("Dragon/dragon.stl", .model)], isForgeProject: false)
        var details = ProjectDetails()
        details.created = Date(timeIntervalSinceReferenceDate: 0)
        let utc = TimeZone(identifier: "UTC")!, tokyo = TimeZone(identifier: "Asia/Tokyo")!
        let inUTC = LibraryInfoFacts(item: .project(project), details: details, metadata: nil, place: "", timeZone: utc)
        let inTokyo = LibraryInfoFacts(item: .project(project), details: details, metadata: nil, place: "", timeZone: tokyo)
        // 2001-01-01 00:00 UTC is 09:00 in Tokyo, whatever the device's own zone.
        #expect(value("created", in: inUTC)?.contains("12:00") == true)
        #expect(value("created", in: inTokyo)?.contains("9:00") == true)
    }

    @Test func gcodeWaitsForItsMetadataThenShowsIt() {
        let gcode = Self.file("benchy.gcode", .gcode)
        let reading = LibraryInfoFacts(item: .file(gcode, in: nil), details: nil, metadata: .reading, place: "", timeZone: .gmt)
        #expect(ids(reading).suffix(3) == ["print-time", "filament", "layer-height"])
        #expect(reading.facts.suffix(3).allSatisfy { $0.isPending })

        var metadata = GCodeDocument.Metadata()
        metadata.estimatedDuration = .seconds(3 * 3600 + 12 * 60)
        metadata.filamentGrams = 12
        metadata.layerHeight = 0.2
        let read = LibraryInfoFacts(item: .file(gcode, in: nil), details: nil, metadata: .read(metadata), place: "", timeZone: .gmt)
        #expect(ids(read) == ["kind", "size", "modified", "where", "on-device", "print-time", "filament", "layer-height"])
        #expect(value("kind", in: read) == "G-code")
        #expect(value("on-device", in: read) == "Yes")
        #expect(value("filament", in: read) == "12 g")
        #expect(value("layer-height", in: read) == "0.20 mm")
        #expect(!read.facts.contains { $0.isPending })

        let unreadable = LibraryInfoFacts(item: .file(gcode, in: nil), details: nil, metadata: .read(nil), place: "", timeZone: .gmt)
        #expect(!ids(unreadable).contains("print-time"))
    }

    @Test func iCloudOnlyFileIsNotOnThisDevice() {
        let stl = Self.file("Minis/knight.stl", .model, inCloud: true)
        let facts = LibraryInfoFacts(item: .file(stl, in: nil), details: nil, metadata: nil, place: "", timeZone: .gmt)
        #expect(value("kind", in: facts) == "STL Model")
        #expect(value("on-device", in: facts) == "No, in iCloud")
    }

    @Test func scanIsAScan() {
        let scan = Self.file("mug.usdz", .model)
        #expect(LibraryInfoFacts.kind(of: .file(scan, in: nil)) == "USDZ Scan")
    }

    @Test func placeRunsFromTheLocationDownToTheItem() {
        let folder = LibraryFolder(id: UUID(), url: Self.root, name: "3d Printing", isAppFolder: false, isSaveLocation: true)
        let url = Self.root.appendingPathComponent("Minis/Dragon/dragon.stl")
        #expect(LibraryInfoFacts.place(of: url, in: folder, folderPlace: "iCloud Drive") == "iCloud Drive › 3d Printing › Minis › Dragon")
        #expect(LibraryInfoFacts.place(of: url, in: nil, folderPlace: nil) == "Dragon")
    }
}
