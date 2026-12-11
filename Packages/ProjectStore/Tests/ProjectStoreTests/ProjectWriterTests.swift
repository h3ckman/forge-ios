// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import ProjectFormat
import ProjectStore

@Suite("ProjectWriter", .enabled(if: SystemServices.available))
struct ProjectWriterTests {
    func staged() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("stage-\(UUID().uuidString)")
        let capture = url.appendingPathComponent("captures/2026-12-10T1532")
        try FileManager.default.createDirectory(at: capture, withIntermediateDirectories: true)
        try JSONEncoder.forge.encode(CaptureRecord(description: "A hook")).write(to: capture.appendingPathComponent(CaptureRecord.fileName))
        try JSONEncoder.forge.encode(ForgeProjectFile(name: "A hook", captures: ["captures/2026-12-10T1532"])).write(to: url.appendingPathComponent(ProjectLayout.forgeFileName))
        return url
    }

    @Test("A new project lands whole, and the scanner sees it as a project")
    func createsAProject() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("root-\(UUID().uuidString)")
        let location = ProjectLocation.onThisDevice(root)
        let first = try await ProjectWriter.createProject(named: "A hook", from: try staged(), in: location)
        let second = try await ProjectWriter.createProject(named: "A hook", from: try staged(), in: location)
        #expect(first.lastPathComponent == "A hook")
        #expect(second.lastPathComponent == "A hook 2")
        #expect(FileManager.default.fileExists(atPath: first.appendingPathComponent("captures/2026-12-10T1532/capture.json").path))
        let library = try ProjectScanner.scan(root: root)
        #expect(library.projects.map(\.name) == ["A hook", "A hook 2"])
        let allForge = library.projects.allSatisfy { $0.isForgeProject }
        #expect(allForge)
    }
}
