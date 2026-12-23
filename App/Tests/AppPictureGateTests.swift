// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ModelViewer
import Testing
@testable import Forge

/// The app's own model pictures read past the Quick Look extensions' 120 MB gate for files read
/// whole (https://github.com/h3ckman/forge-ios/issues/424).
@Suite("App picture gate") struct AppPictureGateTests {
    /// A tetrahedron in OBJ, padded past the extensions' gate with comment lines, so it's a
    /// small model in a file read whole that's over the gate.
    private static func paddedOBJ() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("padded-\(UUID()).obj")
        let model = "v 0 0 0\nv 10 0 0\nv 0 10 0\nv 0 0 10\nf 1 3 2\nf 1 2 4\nf 1 4 3\nf 2 3 4\n"
        FileManager.default.createFile(atPath: url.path, contents: Data(model.utf8))
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }
        try handle.seekToEnd()
        let line = "# " + String(repeating: "x", count: 1_021) + "\n"  // 1 KB
        let chunk = Data(String(repeating: line, count: 1_024).utf8)  // 1 MB
        for _ in 0..<(PreviewModelLoader.maxParsedFileBytes / chunk.count + 1) {
            try handle.write(contentsOf: chunk)
        }
        return url
    }

    @Test func aFilePastTheExtensionsGateStillGetsAPictureInTheApp() throws {
        let url = try Self.paddedOBJ()
        defer { try? FileManager.default.removeItem(at: url) }
        let bytes = try #require(try url.resourceValues(forKeys: [.fileSizeKey]).fileSize)
        #expect(bytes > PreviewModelLoader.maxParsedFileBytes)

        // The extensions refuse it.
        #expect(throws: PreviewError.tooLarge(bytes: bytes)) {
            try PreviewModelLoader.load(contentsOf: url, targetTriangles: 40_000)
        }
        // The app reads it, and Library's drawn picture (the model page reads the same way) draws it.
        let model = try PreviewModelLoader.loadInApp(contentsOf: url, targetTriangles: 40_000)
        #expect(model.fileTriangleCount == 4)
        #expect(LibraryThumbnails.drawn(url, pixels: 64) != nil)
    }
}
