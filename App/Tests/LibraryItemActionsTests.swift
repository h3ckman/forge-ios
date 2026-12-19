// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import ProjectFormat
@testable import Forge

/// What each Library item does when tapped and offers in its menu (the L1 spec's table), and
/// that nothing renames, moves or deletes (forge D-12).
@Suite("Library item actions") struct LibraryItemActionsTests {
    static let root = URL(fileURLWithPath: "/Library Actions", isDirectory: true)

    static func file(_ path: String, _ kind: ProjectFile.Kind, folder: String = "", days: Double = 1) -> ProjectFile {
        ProjectFile(url: root.appendingPathComponent(path), kind: kind, folder: folder, size: 1000,
                    modified: Date(timeIntervalSinceReferenceDate: days * 86_400))
    }

    static func project(_ name: String, _ files: [ProjectFile]) -> Project {
        Project(url: root.appendingPathComponent(name), name: name, files: files, isForgeProject: false)
    }

    @Test func folderOpensItsPage() {
        let group = ProjectGroup(url: Self.root.appendingPathComponent("Minis"), name: "Minis", groups: [], projects: [], files: [])
        let actions = LibraryItemActions(item: .folder(group), details: nil)
        #expect(actions.primary == .page(.folder(group.url)))
        #expect(actions.top.isEmpty)
        #expect(actions.more == [.getInfo, .showInFiles(group.url)])
    }

    @Test func projectWithSeveralFilesOpensItsPage() {
        let stl = Self.file("Dragon/dragon.stl", .model)
        let wings = Self.file("Dragon/wings.stl", .model)
        let gcode = Self.file("Dragon/v1/dragon.gcode", .gcode, folder: "v1")
        let project = Self.project("Dragon", [stl, wings, gcode])
        let actions = LibraryItemActions(item: .project(project), details: nil)
        #expect(actions.primary == .page(.project(project.url)))
        #expect(actions.top == [.viewIn3D(stl), .printOnPlate([stl, wings]), .share([stl, wings, gcode])])
        #expect(actions.more == [.getInfo, .showInFiles(project.url)])
    }

    @Test func gcodeOnlyProjectPrintsItsNewestGCode() {
        let old = Self.file("Benchy/a.gcode", .gcode, days: 1)
        let new = Self.file("Benchy/b.gcode", .gcode, days: 3)
        let project = Self.project("Benchy", [old, new])
        let actions = LibraryItemActions(item: .project(project), details: nil)
        #expect(actions.top.contains(.printSheet(new)))
        #expect(!actions.top.contains { if case .printOnPlate = $0 { true } else { false } })
    }

    /// forge-ios#227: a project of one model behaves as that model, with Show Project.
    @Test func oneFileProjectBehavesAsItsFile() {
        let stl = Self.file("Knight/knight.stl", .model)
        let project = Self.project("Knight", [stl])
        let actions = LibraryItemActions(item: .project(project), details: nil)
        #expect(actions.primary == .modelPage(stl))
        #expect(actions.top == [.viewIn3D(stl), .printOnPlate([stl]), .share([stl])])
        #expect(actions.more == [.getInfo, .showInFiles(project.url), .showProject(project.url)])
    }

    @Test func modelOpensItsPageAndOffersViewPrintShare() {
        let stl = Self.file("hook.stl", .model)
        let actions = LibraryItemActions(item: .file(stl, in: nil), details: nil)
        #expect(actions.primary == .modelPage(stl))
        #expect(actions.top == [.viewIn3D(stl), .printOnPlate([stl]), .share([stl])])
        #expect(actions.more == [.getInfo, .showInFiles(Self.root)])
    }

    @Test func gcodeLooksAndPrintsThroughTheSheet() {
        let gcode = Self.file("benchy.gcode", .gcode)
        let actions = LibraryItemActions(item: .file(gcode, in: nil), details: nil)
        #expect(actions.primary == .viewIn3D(gcode))
        #expect(actions.top == [.viewIn3D(gcode), .printSheet(gcode), .share([gcode])])
    }

    @Test func scanLooksAndShares() {
        let scan = Self.file("mug.usdz", .model)
        let actions = LibraryItemActions(item: .file(scan, in: nil), details: nil)
        #expect(actions.primary == .viewIn3D(scan))
        #expect(actions.top == [.viewIn3D(scan), .share([scan])])
    }

    @Test func otherFileShowsItsInfo() {
        let step = Self.file("bracket.step", .model)
        let actions = LibraryItemActions(item: .file(step, in: nil), details: nil)
        #expect(actions.primary == .getInfo)
        #expect(actions.top == [.share([step])])
    }

    /// Words: G-code and Scan, never Prints or Capture.
    @Test func linesUseTheGlossary() {
        let gcode = Self.file("Vase/v/vase.gcode", .gcode, folder: "v")
        let project = Self.project("Vase", [Self.file("Vase/vase.stl", .model), gcode])
        #expect(LibraryItem.project(project).line(nil) == "1 model · 1 G-code")
        let scanProject = Self.project("Mug", [Self.file("Mug/captures/one/model.usdz", .model, folder: "captures/one")])
        let details = ProjectDetails(captures: [.init(id: scanProject.url, description: "Mug", photos: 3, dimensions: 2, created: .distantPast)])
        #expect(LibraryItem.project(scanProject).line(details) == "Scan · 3 photos · 2 measurements")
        #expect(LibraryItem.file(gcode, in: nil).kindWord == "G-code")
    }
}
