// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import ProjectFormat
import ProjectStore
@testable import Forge

/// Share sends a copy of a Library file: the same bytes and name, the original untouched.
@Suite("Library file transfer") struct LibraryFileTransferTests {
    @Test func exportsACopyWithTheSameBytesAndName() async throws {
        let folder = URL.temporaryDirectory.appending(path: "LibraryFileTransferTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        let staging = folder.appending(path: "Staging", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let original = folder.appending(path: "Twisted Vase.stl")
        let bytes = Data("solid vase\nendsolid vase\n".utf8)
        try bytes.write(to: original)
        let modified = try original.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate

        let file = ProjectFile(url: original, kind: .model, folder: "", size: Int64(bytes.count), modified: modified)
        let transfer = LibraryFileTransfer(file: file, location: .onThisDevice(folder), name: file.name)
        let copy = try await transfer.staged(in: staging)

        #expect(copy.lastPathComponent == "Twisted Vase.stl")
        #expect(copy.standardizedFileURL != original.standardizedFileURL)
        #expect(try Data(contentsOf: copy) == bytes)
        #expect(try Data(contentsOf: original) == bytes)
        #expect(try original.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate == modified)
    }
}
