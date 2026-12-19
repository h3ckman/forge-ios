// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore

/// Files what the share extension left in the app group's inbox into the save location,
/// and keeps the extension's list of projects current (forge-ios docs/app/files-and-ar.md).
enum SharedImports {
    static let didFile = Notification.Name("SharedImports.didFile")

    /// Where shared items become projects: the Library's save location (D-12 rev 6).
    @MainActor static var currentLocation: ProjectLocation { ProjectsStore.shared.saveLocation }

    /// Files every waiting request; returns one line per request for the person.
    @MainActor static func fileWaiting() async -> [String] {
        guard let inbox = ShareInbox() else { return [] }
        let location = currentLocation
        var messages: [String] = []
        for (folder, request) in inbox.pending() {
            do {
                let result = try await inbox.file(request, from: folder, into: location)
                messages.append(result.files.isEmpty
                    ? String(localized: "Saved the link in \(result.projectName).")
                    : String(localized: "Added \(result.files.formatted(.list(type: .and))) to \(result.projectName)."))
            } catch {
                messages.append(String(localized: "Couldn't add a shared item: \(error.localizedDescription)"))
            }
        }
        if !messages.isEmpty { NotificationCenter.default.post(name: didFile, object: nil) }
        return messages
    }

    /// Tells the share extension which projects it can offer: those in the save location,
    /// which is where it files into.
    static func publish(_ library: ProjectGroup, root: URL) {
        guard let inbox = ShareInbox() else { return }
        let rootPath = root.standardizedFileURL.path
        let choices = library.allProjects.compactMap { project -> ProjectChoice? in
            let path = project.url.standardizedFileURL.path
            guard path.hasPrefix(rootPath) else { return nil }
            let relative = path.dropFirst(rootPath.count).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            return relative.isEmpty ? nil : ProjectChoice(name: project.name, relativePath: relative)
        }
        try? inbox.writeProjectChoices(choices)
    }
}
