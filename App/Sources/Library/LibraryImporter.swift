// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore

/// Import a Model: copies the picked files into a new project in the save location. Thingforge
/// never moves or changes the originals (forge D-12); the only thing it removes is its own
/// staging folder.
enum LibraryImporter {
    /// Copies `urls` into a new project named for the first one, re-reads Library, and returns
    /// the new project's folder.
    @MainActor static func importFiles(_ urls: [URL], store: ProjectsStore) async throws -> URL {
        let name = urls[0].deletingPathExtension().lastPathComponent
        let staged = FileManager.default.temporaryDirectory.appendingPathComponent("Import-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: staged) }
        // A file in iCloud downloads while it's copied: off the main thread.
        try await Task.detached {
            try FileManager.default.createDirectory(at: staged, withIntermediateDirectories: true)
            for url in urls {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                try FileManager.default.copyItem(at: url, to: staged.appendingPathComponent(url.lastPathComponent))
            }
            let sources = urls.map { ImportedSource(file: $0.lastPathComponent) }
            try JSONEncoder.forge.encode(ForgeProjectFile(name: name, sources: sources))
                .write(to: staged.appendingPathComponent(ProjectLayout.forgeFileName))
        }.value
        let project = try await ProjectWriter.createProject(named: name, from: staged, in: store.saveLocation)
        await store.refresh(force: true)
        return project
    }
}
