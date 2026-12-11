// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import ProjectFormat
import ProjectStore

@Suite("Share inbox", .enabled(if: SystemServices.available))
struct ShareInboxTests {
    let inbox = ShareInbox(root: FileManager.default.temporaryDirectory.appendingPathComponent("inbox-\(UUID().uuidString)"))
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("projects-\(UUID().uuidString)")

    /// A submitted request holding `files` (name → contents).
    func submit(_ files: [String: String], target: ShareRequest.Target, url: URL? = nil, title: String? = nil) throws -> URL {
        let folder = try inbox.newRequestFolder()
        for (name, text) in files {
            try Data(text.utf8).write(to: folder.appendingPathComponent(ShareInbox.filesFolder).appendingPathComponent(name))
        }
        let shared = files.keys.sorted().map { ShareRequest.SharedFile(name: $0, url: url) }
        try inbox.submit(ShareRequest(files: shared, title: title, target: target), in: folder)
        return folder
    }

    @Test("Half-written requests aren't picked up")
    func onlySubmittedRequests() throws {
        _ = try inbox.newRequestFolder()
        #expect(inbox.pending().isEmpty)
        _ = try submit(["a.stl": "solid a"], target: .newProject(name: "A"))
        #expect(inbox.pending().count == 1)
    }

    @Test("A new project gets the files and a forge.json with their sources")
    func newProject() async throws {
        let link = URL(string: "https://example.com/files/bracket.stl")!
        _ = try submit(["bracket.stl": "solid b"], target: .newProject(name: "Bracket"), url: link, title: "Wall bracket")
        let (folder, request) = try #require(inbox.pending().first)
        let result = try await inbox.file(request, from: folder, into: .onThisDevice(root))
        #expect(result.createdProject)
        #expect(result.project.lastPathComponent == "Bracket")
        #expect(FileManager.default.fileExists(atPath: result.project.appendingPathComponent("bracket.stl").path))
        let forge = try JSONDecoder.forge.decode(ForgeProjectFile.self, from: Data(contentsOf: result.project.appendingPathComponent("forge.json")))
        #expect(forge.sources?.first?.file == "bracket.stl")
        #expect(forge.sources?.first?.url == link)
        #expect(forge.sources?.first?.title == "Wall bracket")
        #expect(inbox.pending().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: folder.path))
        let library = try ProjectScanner.scan(root: root)
        #expect(library.projects.map(\.name) == ["Bracket"])
    }

    @Test("Adding to an existing project never replaces a file and keeps its forge.json")
    func existingProject() async throws {
        let project = root.appendingPathComponent("Models/Hook", isDirectory: true)
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        try Data("original".utf8).write(to: project.appendingPathComponent("hook.stl"))
        try JSONEncoder.forge.encode(ForgeProjectFile(name: "Hook", captures: ["captures/x"])).write(to: project.appendingPathComponent("forge.json"))

        _ = try submit(["hook.stl": "new"], target: .existing(relativePath: "Models/Hook", name: "Hook"))
        let (folder, request) = try #require(inbox.pending().first)
        let result = try await inbox.file(request, from: folder, into: .onThisDevice(root))
        #expect(!result.createdProject)
        #expect(result.files == ["hook 2.stl"])
        #expect(try String(contentsOf: project.appendingPathComponent("hook.stl"), encoding: .utf8) == "original")
        #expect(try String(contentsOf: project.appendingPathComponent("hook 2.stl"), encoding: .utf8) == "new")
        let forge = try JSONDecoder.forge.decode(ForgeProjectFile.self, from: Data(contentsOf: project.appendingPathComponent("forge.json")))
        #expect(forge.captures == ["captures/x"])
        #expect(forge.sources?.map(\.file) == ["hook 2.stl"])
    }

    @Test("A project that's gone becomes a new one; paths can't climb out of the folder")
    func missingOrEscapingProject() async throws {
        _ = try submit(["a.3mf": "zip"], target: .existing(relativePath: "Gone", name: "Gone"))
        let (folder, request) = try #require(inbox.pending().first)
        let result = try await inbox.file(request, from: folder, into: .onThisDevice(root))
        #expect(result.createdProject && result.project.lastPathComponent == "Gone")

        _ = try submit(["b.stl": "x"], target: .existing(relativePath: "../", name: "Escape"))
        let (folder2, request2) = try #require(inbox.pending().first)
        let result2 = try await inbox.file(request2, from: folder2, into: .onThisDevice(root))
        #expect(result2.createdProject && result2.project.deletingLastPathComponent().standardizedFileURL == root.standardizedFileURL)
    }

    @Test("A shared page with no files is kept as a link")
    func linkOnly() async throws {
        let folder = try inbox.newRequestFolder()
        let page = URL(string: "https://www.printables.com/model/123-clip")!
        try inbox.submit(ShareRequest(files: [], pageURL: page, title: "Cable clip", target: .newProject(name: "Cable clip")), in: folder)
        let (f, request) = try #require(inbox.pending().first)
        let result = try await inbox.file(request, from: f, into: .onThisDevice(root))
        let forge = try JSONDecoder.forge.decode(ForgeProjectFile.self, from: Data(contentsOf: result.project.appendingPathComponent("forge.json")))
        #expect(forge.sources == [ImportedSource(file: nil, url: page, title: "Cable clip", imported: request.created)])
    }

    @Test func projectChoicesRoundTrip() throws {
        #expect(inbox.projectChoices().isEmpty)
        try inbox.writeProjectChoices([ProjectChoice(name: "Hook", relativePath: "Models/Hook")])
        #expect(inbox.projectChoices() == [ProjectChoice(name: "Hook", relativePath: "Models/Hook")])
    }
}
