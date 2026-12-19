// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat

extension LibraryItem {
    /// One line in the glossary's words, for the rebuilt Library's cards and rows: "1 model ·
    /// 1 G-code", "Scan · 3 photos · 2 measurements", "G-code · 2.4 MB", "4 items". `summary`
    /// keeps today's words for the old views.
    func line(_ details: ProjectDetails?) -> String {
        if isCapture(details), let scan = details?.captures.first {
            var parts = [String(localized: "Scan")]
            if scan.photos > 0 {
                parts.append(scan.photos == 1 ? String(localized: "1 photo") : String(localized: "\(scan.photos) photos"))
            }
            if scan.dimensions > 0 {
                parts.append(scan.dimensions == 1 ? String(localized: "1 measurement") : String(localized: "\(scan.dimensions) measurements"))
            }
            return parts.joined(separator: " · ")
        }
        switch self {
        case .folder(let group):
            let count = group.groups.count + group.projects.count + group.files.count
            return count == 1 ? String(localized: "1 item") : String(localized: "\(count) items")
        case .file(let file, _):
            var parts = [kindWord]
            if let size = file.size { parts.append(size.formatted(.byteCount(style: .file))) }
            return parts.joined(separator: " · ")
        case .project(let project):
            var parts: [String] = []
            let models = project.files.count { $0.kind == .model && !$0.folder.hasPrefix(ProjectLayout.capturesFolder) }
            if models > 0 { parts.append(models == 1 ? String(localized: "1 model") : String(localized: "\(models) models")) }
            let newest = project.files.filter { $0.kind == .gcode }.max { ($0.modified ?? .distantPast) < ($1.modified ?? .distantPast) }
            if let newest, let duration = details?.prints[newest.url]?.duration {
                parts.append(String(localized: "prints in \(duration.formatted(.units(allowed: [.hours, .minutes], width: .narrow)))"))
            } else if project.gcodeCount > 0 {
                parts.append(String(localized: "\(project.gcodeCount) G-code"))
            } else if models > 0 {
                parts.append(String(localized: "not sliced yet"))
            }
            if let scans = details?.captures.count, scans > 0 {
                parts.append(scans == 1 ? String(localized: "1 scan") : String(localized: "\(scans) scans"))
            }
            return parts.joined(separator: " · ")
        }
    }

    /// What the item is, in one word: Folder, Project, Model, G-code, Scan, or a file's
    /// extension (STEP). The glossary's nouns, in the Shared table: Library and Search show them.
    var kindWord: String {
        switch self {
        case .folder: String(localized: "Folder", table: "Shared", comment: "What an item is: a folder")
        case .project: String(localized: "Project", table: "Shared", comment: "What an item is: a project")
        case .file(let file, _):
            if file.kind == .gcode { String(localized: "G-code", table: "Shared", comment: "What an item is: a G-code file") }
            else if file.isUSDZ || file.folder.hasPrefix(ProjectLayout.capturesFolder) {
                String(localized: "Scan", table: "Shared", comment: "What an item is: a scan")
            }
            else if file.opensOnPlate { String(localized: "Model", table: "Shared", comment: "What an item is: a model") }
            else { file.url.pathExtension.uppercased() }
        }
    }
}
