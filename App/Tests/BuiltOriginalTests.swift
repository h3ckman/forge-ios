// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Foundation
import Sampo3DGeometry
import Testing
@testable import Forge

/// The Originals built on the device, on Sampo3D's core: their presets, sizes and checks. The
/// volumes are the ones CatalogKit's own shapes were pinned to before the core built them.
@Suite("Originals built on the device") @MainActor
struct BuiltOriginalTests {
    static func original(_ key: String) throws -> BuiltOriginal {
        let item = try #require(try CatalogContent.bundled().originals.first { $0.id.key == key })
        return try #require(BuiltOriginal(item))
    }

    static func volume(_ original: BuiltOriginal, _ sizes: [String: Double]) async throws -> Double {
        try await original.build(sizes).parts.reduce(0) { $0 + $1.stats.volume }
    }

    @Test func everyOriginalWithoutFilesBuildsAtItsPreset() async throws {
        let built = try CatalogContent.bundled().originals.filter { $0.access == .build }
        #expect(built.count == 7)
        for item in built {
            let original = try #require(BuiltOriginal(item), "\(item.id.key)")
            #expect(original.findings(original.presetSizes).isEmpty, "\(item.id.key)")
            let result = try await original.build(original.presetSizes)
            #expect(result.parts.allSatisfy { $0.stats.isWatertight }, "\(item.id.key)")
        }
    }

    @Test func aBoxHasItsExactVolumeAndSize() async throws {
        let cube = try Self.original("calibration-cube")
        let result = try await cube.build(["width": 20, "depth": 10, "height": 5])
        #expect(abs(result.parts[0].stats.volume - 1000) < 1e-3)
        let size = try #require(result.size)
        #expect(size == SIMD3<Float>(20, 10, 5))
        #expect(result.parts[0].stats.bounds?.min.z == 0)
    }

    /// Ninety-six sides, as the recipes had: within a tenth of a percent of the true solid.
    @Test func roundShapesApproachTheirVolume() async throws {
        let cylinder = try await Self.volume(Self.original("cylinder"), ["diameter": 20, "height": 10])
        #expect(abs(cylinder - .pi * 100 * 10) / (.pi * 1000) < 0.001)
        let tube = try await Self.volume(Self.original("round-spacer"), ["outer_diameter": 20, "inner_diameter": 10, "height": 10])
        #expect(abs(tube - .pi * (100 - 25) * 10) / (.pi * 750) < 0.001)
        let cone = try await Self.volume(Self.original("cone"), ["bottom_diameter": 20, "top_diameter": 0, "height": 30])
        #expect(abs(cone - .pi * 100 * 30 / 3) / (.pi * 1000) < 0.001)
    }

    @Test func pyramidAndHexHaveTheirExactVolumes() async throws {
        let pyramid = try await Self.volume(Self.original("pyramid"), ["base": 30, "height": 30])
        #expect(abs(pyramid - 30 * 30 * 30 / 3) < 1e-3)
        let hexagon = try await Self.original("hex-prism").build(["across_flats": 10, "height": 10])
        #expect(abs(hexagon.parts[0].stats.volume - 3.0.squareRoot() / 2 * 100 * 10) < 1e-3)
        #expect(abs(Double(try #require(hexagon.size).y) - 10) < 1e-4)
    }

    /// The page offers the preset's own sizes, in the order the Originals listed them: a tube's
    /// diameters and height, not a box's.
    @Test func theSizesAreThePresetsOwnInTheirOrder() throws {
        let spacer = try Self.original("round-spacer")
        #expect(spacer.fields.map(\.id) == ["outer_diameter", "inner_diameter", "height"])
        #expect(spacer.fields.first { $0.id == "inner_diameter" }?.summary == "The tube's hole: a screw's size plus 0.2 mm for a free fit.")
        #expect(try Self.original("calibration-cube").fields.map(\.id) == ["width", "depth", "height"])
        #expect(try Self.original("first-layer-square").fields.map(\.id) == ["width", "depth", "height"])
        #expect(try Self.original("cone").fields.map(\.id) == ["bottom_diameter", "top_diameter", "height"])
        #expect(try Self.original("hex-prism").fields.map(\.id) == ["across_flats", "height"])
        #expect(spacer.presetSizes == ["outer_diameter": 12, "inner_diameter": 5.2, "height": 10])
        #expect(spacer.values(["height": 20])["shape"] == "tube")
    }

    @Test func aHoleTooWideForItsTubeIsSaidInWords() throws {
        let spacer = try Self.original("round-spacer")
        let findings = spacer.findings(["outer_diameter": 12, "inner_diameter": 11.5])
        #expect(findings.map(\.key) == ["basic-shape.hole_too_wide"])
        let units = DisplayUnits(length: .millimeters, locale: Locale(identifier: "en_US"))
        #expect(GeneratorFindingMessage.text(for: findings[0], field: nil, units: units)
            == "Make the hole at most 10.8 mm wide: 1.2 mm smaller than the outside, so the wall holds.")
    }

    /// Discover's cards judge fit by the preset's size, now that the catalog gives none.
    @Test func originalsAreSizedForTheirCards() async throws {
        let sized = await BuiltOriginal.sized(try CatalogContent.bundled().originals)
        let cube = try #require(sized.first { $0.id.key == "calibration-cube" })
        #expect(cube.printSize == Dimensions(x: 20, y: 20, z: 20))
        let square = try #require(sized.first { $0.id.key == "first-layer-square" })
        #expect(abs((square.printSize?.z ?? 0) - 0.3) < 1e-4)
    }
}
