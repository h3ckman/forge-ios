// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import CatalogKit
#if canImport(CryptoKit)
import CatalogKitApple
#endif

/// forge's shared catalogue item (`spec/catalog-item.schema.json`): every example decodes and
/// writes back the same JSON, except an Original's old `shape`, which is written back as the
/// Basic Shape generator it's read as. The examples are copied from forge by `sync-catalog.py`.
@Suite("Shared catalogue format")
struct SharedFormatTests {
    static let examples: [String] = {
        guard let dir = Bundle.module.url(forResource: "catalog-item", withExtension: nil, subdirectory: "Fixtures/spec"),
              let names = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return [] }
        return names.filter { $0.hasSuffix(".json") }.map { String($0.dropLast(5)) }.sorted()
    }()

    static func example(_ name: String) throws -> Data {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures/spec/catalog-item"))
        return try Data(contentsOf: url)
    }

    @Test func everyExampleIsHere() {
        #expect(Set(Self.examples).isSuperset(of: ["featured-nasa", "myminifactory", "original", "thingiverse"]))
    }

    @Test(arguments: examples)
    func roundTrips(_ name: String) throws {
        let data = try Self.example(name)
        let item = try JSONDecoder().decode(CatalogItem.self, from: data)
        let written = try JSONEncoder().encode(item)
        var original = Self.pruned(try JSONSerialization.jsonObject(with: data))
        var rewritten = Self.pruned(try JSONSerialization.jsonObject(with: written))
        if var old = original as? [String: Any], old.removeValue(forKey: "shape") != nil,
           var new = rewritten as? [String: Any], (new.removeValue(forKey: "generator") as? [String: Any])?["id"] as? String == "basic-shape" {
            original = old
            rewritten = new
        }
        #expect(Self.same(original, rewritten), "\(name) wrote \(String(decoding: written, as: UTF8.self))")
        #expect(try JSONDecoder().decode(CatalogItem.self, from: written) == item)
    }

    @Test func examplesReadIntoTheirSwiftNames() throws {
        let decoder = JSONDecoder()
        let nasa = try decoder.decode(CatalogItem.self, from: Self.example("featured-nasa"))
        #expect(nasa.id == .init(source: .featured, key: "nasa-mars-2020-wheel"))
        #expect(nasa.title == "Mars 2020 rover wheel")
        #expect(nasa.license.isPublicDomain)
        #expect(nasa.files.first?.units == .inches)
        #expect(nasa.files.first?.format == "stl")
        #expect(nasa.files.first?.bytes == 2266484)
        #expect(nasa.dimensions == Dimensions(x: 127, y: 127, z: 73.7))
        #expect(nasa.published == CatalogDate.parse("2026-12-12"))
        #expect(nasa.access == .download)

        let mmf = try decoder.decode(CatalogItem.self, from: Self.example("myminifactory"))
        #expect(mmf.license.id == "LicenseRef-MyMiniFactory")
        #expect(!mmf.license.allowsCommercialUse && mmf.license.allowsDerivatives)
        #expect(mmf.images.first?.thumbnail?.absoluteString.contains("230X230") == true)
        #expect(mmf.material == "PLA")
        #expect(mmf.nozzle == 0.4)
        #expect(mmf.printSettings == ["layer_height": .number(0.12), "supports": .text("tree"), "infill_density": .number(15)])
        #expect(mmf.notes == ["Presupported; print upright on its base."])
        #expect(mmf.metrics == CatalogMetrics(likes: 214, makes: 3, views: 5130))
        #expect(mmf.flags == [.aiGenerated, .presupported])
        #expect(mmf.creator?.image != nil)
        #expect(mmf.printMinutes == 95 && mmf.filamentGrams == 6.5)

        let thing = try decoder.decode(CatalogItem.self, from: Self.example("thingiverse"))
        #expect(thing.flags == [.remix, .staffPick])
        #expect(thing.basedOn == [.page(URL(string: "https://www.thingiverse.com/thing:1234567")!)])
        #expect(thing.published == SiteRequest.date("2026-10-21T09:12:44Z"))
        #expect(thing.modified == SiteRequest.date("2026-11-02T18:30:00Z"))
        #expect(thing.metrics?.comments == 4 && thing.metrics?.remixes == 2)

        let original = try decoder.decode(CatalogItem.self, from: Self.example("original"))
        // Written before Originals were generator presets: its `shape` reads as Basic Shape.
        #expect(original.access == .build)
        #expect(original.generator == CatalogGenerator(id: "basic-shape", version: 1, values: [
            "shape": .text("tube"), "outer_diameter": .number(12), "inner_diameter": .number(5.2), "height": .number(10),
        ]))
        #expect(original.dimensions == nil)
        #expect(original.printSize == nil)  // the app sizes a built Original from its build
    }

    @Test func newFieldsRoundTrip() throws {
        let item = CatalogItem(
            id: .init(source: "thingiverse", key: "1"), title: "Remix", license: .unknown,
            testPrinted: true, material: "PETG", nozzle: 0.6, printMinutes: 240, filamentGrams: 82.5,
            testPrinter: "Voron 2.4", parts: 5, printSettings: ["supports": .flag(true), "brim_width": .number(5)],
            created: CatalogDate.parse("2025-01-02"), published: CatalogDate.parse("2025-03-04T10:20:30.5Z"),
            modified: CatalogDate.parse("2025-04-01"),
            basedOn: [.item(.init(source: "thingiverse", key: "2")), .page(URL(string: "https://example.org/parent")!)]
        )
        let json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(item)) as? [String: Any])
        #expect(json["dateCreated"] as? String == "2025-01-02")
        #expect(json["datePublished"] as? String == "2025-03-04T10:20:30.500Z")
        let printing = try #require(json["printing"] as? [String: Any])
        #expect(printing["tested"] as? Bool == true)
        #expect(printing["material"] as? String == "PETG")
        #expect(printing["time"] as? Double == 240 && printing["weight"] as? Double == 82.5)
        #expect(printing["printer"] as? String == "Voron 2.4" && printing["parts"] as? Int == 5)
        #expect(json["dateModified"] as? String == "2025-04-01")
        let decoded = try JSONDecoder().decode(CatalogItem.self, from: JSONEncoder().encode(item))
        #expect(decoded == item)
    }

    @Test func readersSkipWhatTheyDontKnow() throws {
        let json = #"""
        {"id": {"source": "featured", "key": "x"}, "name": "X", "license": {"id": "CC0-1.0", "name": "CC0"},
         "flags": ["remix", "glows-in-the-dark"], "somethingNew": {"a": 1},
         "printing": {"settings": {"future_setting": "on"}, "speed": 3}}
        """#
        let item = try JSONDecoder().decode(CatalogItem.self, from: Data(json.utf8))
        #expect(item.flags == [.remix])
        #expect(item.printSettings["future_setting"] == .text("on"))
    }

    /// An Original saved in the synthesized shape, when it carried a `shape` recipe: it reads as
    /// the Basic Shape generator at that shape's defaults, so Saved keeps building it.
    @Test func anOriginalSavedWithAShapeReadsAsBasicShape() async throws {
        let json = #"""
        [{"saved": "2026-12-10T08:00:00Z", "item": {
          "id": {"source": "originals", "key": "hex-prism"}, "title": "Hex prism", "summary": "A hexagonal prism.",
          "creator": {"name": "Thingforge"}, "license": {"id": "CC-BY-NC-SA-4.0", "name": "CC BY-NC-SA 4.0"},
          "images": [], "files": [], "links": [], "tags": ["hexagon"], "categories": ["shapes"], "notes": [],
          "testPrinted": false, "flags": [], "extras": {},
          "shape": {"kind": "hexPrism", "parameters": [
            {"name": "across_flats", "title": "Across flats", "default": 10, "min": 3, "max": 150, "step": 0.5, "unit": "mm"},
            {"name": "height", "title": "Height", "default": 20, "min": 1, "max": 200, "step": 0.5, "unit": "mm"}]}}}]
        """#
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("catalogkit-\(UUID().uuidString)/saved.json")
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(json.utf8).write(to: file)
        let item = try #require(await SavedItems(file: file).items.first)
        #expect(item.title == "Hex prism")
        #expect(item.access == .build)
        #expect(item.generator == CatalogGenerator(id: "basic-shape", version: 1, values: [
            "shape": .text("hex_prism"), "across_flats": .number(10), "height": .number(20),
        ]))
        let rewritten = try JSONSerialization.jsonObject(with: JSONEncoder().encode(item)) as? [String: Any]
        #expect(rewritten?["shape"] == nil && rewritten?["generator"] != nil)
    }

    @Test func itemsSavedBeforeTheSharedFormatStillLoad() async throws {
        // The synthesized shape CatalogItem had before, as SavedItems wrote it.
        let json = #"""
        [{"saved": "2026-12-10T08:00:00Z", "item": {
          "id": {"source": "myminifactory", "key": "1002"}, "title": "Cable clip", "summary": "A clip.",
          "creator": {"name": "tidydesk"}, "license": {"id": "LicenseRef-MyMiniFactory", "name": "MyMiniFactory licence",
          "terms": "Download - Share - Remix", "derivatives": true},
          "images": [{"url": "https://cdn.example/a.jpg", "thumbnail": "https://cdn.example/a-small.jpg"}],
          "files": [{"name": "clip.stl", "url": "https://example.org/clip.stl", "format": "stl", "bytes": 10, "units": "mm",
                     "dimensions": {"x": 1, "y": 2, "z": 3}}],
          "links": [{"title": "Guide", "url": "https://example.org/guide"}], "pageURL": "https://example.org/1002",
          "tags": ["cable"], "categories": ["household"], "notes": ["Print flat."], "testPrinted": true,
          "published": "2025-03-04T10:20:30Z", "flags": ["remix"], "extras": {}}}]
        """#
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("catalogkit-\(UUID().uuidString)/saved.json")
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(json.utf8).write(to: file)
        let items = SavedItems(file: file)
        let item = try #require(await items.items.first)
        #expect(item.title == "Cable clip")
        #expect(item.summary == "A clip.")
        #expect(item.images == [CatalogImage(url: URL(string: "https://cdn.example/a.jpg")!, thumbnail: URL(string: "https://cdn.example/a-small.jpg")!)])
        #expect(item.files.first?.dimensions == Dimensions(x: 1, y: 2, z: 3))
        #expect(item.links.first?.title == "Guide")
        #expect(item.pageURL?.absoluteString == "https://example.org/1002")
        #expect(item.notes == ["Print flat."] && item.testPrinted)
        #expect(item.published == SiteRequest.date("2025-03-04T10:20:30Z"))
        #expect(item.flags == [.remix])
        #expect(item.license.allowsDerivatives && !item.license.allowsCommercialUse)
    }

    @Test func bundledListsAreTheSharedFormat() throws {
        let content = try CatalogContent.bundled()
        for item in content.featured.items { #expect(item.source == .featured, "\(item.id)") }
        for item in content.originals { #expect(item.source == .originals, "\(item.id)") }
        #expect(throws: CatalogContent.ContentError.unsupportedFormat("featured")) {
            try CatalogContent(featured: Data(#"{"format": 1, "updated": "", "stories": [], "sections": [], "items": []}"#.utf8),
                               originals: Data(#"{"format": 2, "items": []}"#.utf8),
                               categories: Data(#"{"format": 1, "categories": []}"#.utf8))
        }
    }

    // MARK: - Comparing JSON

    /// Writers leave out empty arrays and objects; so does the comparison.
    static func pruned(_ value: Any) -> Any? {
        if let dict = value as? [String: Any] {
            let kept = dict.compactMapValues(pruned)
            return kept.isEmpty ? nil : kept
        }
        if let array = value as? [Any] {
            return array.isEmpty ? nil : array.map { pruned($0) ?? NSNull() }
        }
        return value
    }

    static func same(_ a: Any?, _ b: Any?) -> Bool {
        switch (a, b) {
        case (nil, nil): return true
        case let (a as [String: Any], b as [String: Any]):
            return Set(a.keys) == Set(b.keys) && a.allSatisfy { same($0.value, b[$0.key]) }
        case let (a as [Any], b as [Any]):
            return a.count == b.count && zip(a, b).allSatisfy { same($0, $1) }
        case let (a as String, b as String): return a == b
        case let (a as NSNumber, b as NSNumber): return a.doubleValue == b.doubleValue
        case (is NSNull, is NSNull): return true
        default: return false
        }
    }

}

@Suite("Checksums")
struct ChecksumTests {
    @Test func readsAndWritesAlgorithmAndHex() throws {
        let md5 = try #require(CatalogChecksum("MD5:9E107D9D372BB6826BD81D3542A419D6"))
        #expect(md5.algorithm == .md5 && md5.description == "md5:9e107d9d372bb6826bd81d3542a419d6")
        #expect(CatalogChecksum("md5:abc") == nil, "wrong length")
        #expect(CatalogChecksum("crc32:12345678") == nil, "unknown algorithm")
        #expect(CatalogChecksum("9e107d9d372bb6826bd81d3542a419d6") == nil, "the algorithm is never guessed")
    }

    #if canImport(CryptoKit)
    @Test func checksAFile() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("checksum-\(UUID().uuidString).txt")
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("The quick brown fox jumps over the lazy dog".utf8).write(to: file)
        #expect(try CatalogChecksum("md5:9e107d9d372bb6826bd81d3542a419d6")!.matches(fileAt: file))
        #expect(try CatalogChecksum("sha256:d7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592")!.matches(fileAt: file))
        #expect(try !CatalogChecksum("md5:00000000000000000000000000000000")!.matches(fileAt: file))
    }
    #endif
}
