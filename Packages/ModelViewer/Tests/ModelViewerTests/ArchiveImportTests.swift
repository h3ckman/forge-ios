// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
@testable import ModelViewer

@Suite("Archives") struct ArchiveImportTests {
    func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("archive-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func unpacksModelsAndGuidesFlatAndLeavesTheRestInside() throws {
        let zip = try #require(Bundle.module.url(forResource: "kit", withExtension: "zip", subdirectory: "Fixtures"))
        let out = try folder()
        defer { try? FileManager.default.removeItem(at: out) }

        let unpacked = try ArchiveImport.unpack(zip, into: out)
        #expect(unpacked.models.map(\.lastPathComponent) == ["wheel.stl", "roof.obj", "wheel 2.stl"])
        #expect(unpacked.others.map(\.lastPathComponent) == ["guide.txt"])
        #expect(Set(try FileManager.default.contentsOfDirectory(atPath: out.path)) == ["wheel.stl", "roof.obj", "wheel 2.stl", "guide.txt"])
        for model in unpacked.models {
            #expect(try MeshImport.read(contentsOf: model).first?.mesh.triangleCount ?? 0 > 0, "\(model.lastPathComponent)")
        }
    }

    @Test func aModelIsNotAnArchive() throws {
        let stl = try #require(Bundle.module.url(forResource: "tetra-binary", withExtension: "stl", subdirectory: "Fixtures"))
        let out = try folder()
        defer { try? FileManager.default.removeItem(at: out) }
        #expect(throws: ArchiveImport.ArchiveError.notAnArchive) { try ArchiveImport.unpack(stl, into: out) }
    }

    @Test func namesStayInsideTheFolder() {
        #expect(ArchiveImport.usable("parts/wheel.stl"))
        #expect(!ArchiveImport.usable("__MACOSX/parts/._wheel.stl"))
        #expect(!ArchiveImport.usable(".hidden/wheel.stl"))
        #expect(!ArchiveImport.usable("photos/wheel.jpg"))
        #expect(!ArchiveImport.usable("parts/"))
        var taken: Set<String> = []
        #expect(ArchiveImport.uniqueName(for: "../../etc/evil.stl", taken: &taken) == "evil.stl")
        #expect(ArchiveImport.uniqueName(for: "a/EVIL.stl", taken: &taken) == "EVIL 2.stl")
    }
}
