// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import ProjectFormat

/// Builds a folder tree from relative paths; a trailing "/" makes an empty folder.
private func tree(_ paths: [String]) throws -> URL {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("pf-\(UUID().uuidString)/Prints")
    for path in paths {
        let url = root.appendingPathComponent(path)
        if path.hasSuffix("/") {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        } else {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data("; test\n".utf8).write(to: url)
        }
    }
    return root
}

private func cleanUp(_ root: URL) { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }

@Suite("ProjectScanner")
struct ScannerTests {
    @Test("A folder of projects is a group; loose root files are Unsorted")
    func basics() throws {
        let root = try tree([
            "loose.stl",
            "notes.txt",
            "Projects/Sign/README.md",
            "Projects/Sign/v1/sign_a.gcode",
            "Projects/Sign/v2_740mm_0.4nozzle/sign_a.gcode",
            "Projects/Sign/v3a_facedown/sign_a.gcode",
            "Projects/Sign/stl/large/sign_a.stl",
            "Projects/Sign/source/profiles/p.json",
            "Projects/Dock/dock.stl",
            "Firmware/Marlin/Configuration.h",
            "Videos/timelapse.mp4",
        ])
        defer { cleanUp(root) }
        let library = try ProjectScanner.scan(root: root)
        #expect(library.files.map(\.name) == ["loose.stl"], "Unsorted holds only models and G-code")
        #expect(library.projects.isEmpty)
        #expect(library.groups.map(\.name) == ["Projects"], "folders without printables are hidden")
        let projects = library.groups[0].projects
        #expect(projects.map(\.name) == ["Dock", "Sign"])
        let sign = projects[1]
        #expect(sign.gcodeCount == 3 && sign.modelCount == 1, "iterations and stl/ belong to the project")
        #expect(sign.files.map(\.folder) == ["stl/large", "v1", "v2_740mm_0.4nozzle", "v3a_facedown"])
    }

    @Test("G-code-only folders are slices of the project that has the models")
    func sliceFolders() throws {
        let root = try tree([
            "Bit Dock/stl/dock.stl",
            "Bit Dock/fitkit2_0.4nozzle_PLA/fit.gcode",
            "Bit Dock/v1-cura_0.4nozzle/dock.gcode",
        ])
        defer { cleanUp(root) }
        let library = try ProjectScanner.scan(root: root)
        #expect(library.projects.map(\.name) == ["Bit Dock"])
        #expect(library.projects[0].gcodeCount == 2)
    }

    @Test("Loose files next to project folders make a group with loose files")
    func groupWithLooseFiles() throws {
        let root = try tree([
            "Sliced Files/a_3h.gcode",
            "Sliced Files/b_1d2h.gcode",
            "Sliced Files/Fan Duct/duct.gcode",
            "Sliced Files/Board Game/Fan Duct/duct2.gcode",
            "Sliced Files/Board Game/tray.gcode",
            "Models/peg.stl",
            "Models/Helmets/Maker A/helmet.stl",
            "Models/Helmets/Maker B/files/helmet_b.stl",
            "Models/Helmets/Maker B/images/",
            "Models/Tiles/Floor/files/floor.stl",
            "Models/Tiles/Floor/images/",
        ])
        defer { cleanUp(root) }
        let library = try ProjectScanner.scan(root: root)
        let sliced = try #require(library.groups.first { $0.name == "Sliced Files" })
        #expect(sliced.files.map(\.name) == ["a_3h.gcode", "b_1d2h.gcode"])
        #expect(sliced.projects.map(\.name) == ["Fan Duct"])
        #expect(sliced.groups.map(\.name) == ["Board Game"], "a G-code folder with a G-code subfolder")
        let models = try #require(library.groups.first { $0.name == "Models" })
        #expect(models.files.map(\.name) == ["peg.stl"])
        #expect(models.groups.map(\.name) == ["Helmets", "Tiles"])
        #expect(models.groups[0].projects.map(\.name) == ["Maker A", "Maker B"])
        #expect(models.groups[1].projects.map(\.name) == ["Floor"], "files/ and images/ are the project's parts")
        #expect(library.groups.flatMap(\.allProjects).count == 5)
    }

    @Test("Folders named for a model format are parts; code checkouts are skipped")
    func partsAndCheckouts() throws {
        let root = try tree([
            "Rifle/rifle_body.stl",
            "Rifle/MRIFLE_MECH_PARTS_STL/gear.stl",
            "Rifle/MRIFLE_MECH_PARTS_STL/MRIFLE_RELOAD_STL_V4/mag.stl",
            "Firmware/Marlin-2.0/platformio.ini",
            "Firmware/Marlin-2.0/buildroot/share/scripts/test.stl",
            "Tools/repo/.git/HEAD",
            "Tools/repo/sample.gcode",
        ])
        defer { cleanUp(root) }
        let library = try ProjectScanner.scan(root: root)
        #expect(library.groups.isEmpty, "the firmware and the checkout are skipped")
        #expect(library.projects.map(\.name) == ["Rifle"])
        #expect(library.projects[0].modelCount == 3)
    }

    @Test("USDZ captures are listed as models, so a folder of them is a project")
    func usdzCaptures() throws {
        let root = try tree(["Scans/Mug/mug.usdz", "Scans/Mug/photos/1.heic"])
        defer { cleanUp(root) }
        let library = try ProjectScanner.scan(root: root)
        #expect(library.groups.map(\.name) == ["Scans"])
        #expect(library.groups.first?.projects.map(\.name) == ["Mug"])
        #expect(library.allProjects.flatMap(\.files).map(\.name) == ["mug.usdz"])
        #expect(ProjectFile.kind(forName: "Scan.USDZ") == .model)
    }

    @Test("forge.json makes a project, whatever is inside")
    func forgeProject() throws {
        let root = try tree([
            "Castle/forge.json",
            "Castle/v001/model.stl",
            "Castle/Towers/tower.stl",
        ])
        defer { cleanUp(root) }
        let library = try ProjectScanner.scan(root: root)
        #expect(library.projects.map(\.name) == ["Castle"])
        #expect(library.projects[0].isForgeProject)
        #expect(library.projects[0].modelCount == 2)
    }

    @Test("Hidden files, __MACOSX, and symlinks are skipped")
    func skipped() throws {
        let root = try tree([
            "Thing/thing.stl",
            "Thing/.hidden.stl",
            "Thing/__MACOSX/thing.stl",
        ])
        defer { cleanUp(root) }
        try FileManager.default.createSymbolicLink(at: root.appendingPathComponent("Thing/loop"), withDestinationURL: root)
        let library = try ProjectScanner.scan(root: root)
        #expect(library.projects.map(\.name) == ["Thing"])
        #expect(library.projects[0].files.map(\.name) == ["thing.stl"])
    }

    @Test("Scanning changes nothing")
    func readOnly() throws {
        let root = try tree(["A/a.stl", "B/v1/b.gcode", "c.gcode"])
        defer { cleanUp(root) }
        func listing() throws -> [String] {
            try FileManager.default.subpathsOfDirectory(atPath: root.path).sorted()
        }
        let before = try listing()
        _ = try ProjectScanner.scan(root: root)
        #expect(try listing() == before)
    }

    @Test("An unreadable root throws")
    func missingRoot() {
        #expect(throws: (any Error).self) {
            try ProjectScanner.scan(root: URL(fileURLWithPath: "/no/such/folder-\(UUID().uuidString)"))
        }
    }

    @Test("Iteration names", arguments: [
        ("v1", true), ("v003 taller arches", true), ("V10-final", true), ("v2_740mm", true),
        ("v3a_facedown", true), ("vase", false), ("v2beta", false), ("version", false), ("1v", false),
    ])
    func iterationNames(name: String, expected: Bool) {
        #expect(ProjectScanner.isIterationName(name) == expected)
    }

    @Test("File kinds")
    func kinds() {
        #expect(ProjectFile.kind(forName: "a.GCODE") == .gcode)
        #expect(ProjectFile.kind(forName: "a.bgcode") == .gcode)
        #expect(ProjectFile.kind(forName: "a.3mf") == .model)
        #expect(ProjectFile.kind(forName: "a.STL") == .model)
        #expect(ProjectFile.kind(forName: "a.zip") == nil)
        #expect(ProjectFile.kind(forName: "a.curaprofile") == nil)
    }

    @Test("iCloud placeholders list as files not on this device, under their real names")
    func placeholders() throws {
        let root = try tree([
            "Hook/.hook.stl.icloud",
            "Hook/hook_0.2.gcode",
            "Hook/.notes.txt.icloud",
            ".loose.3mf.icloud",
        ])
        defer { cleanUp(root) }
        let library = try ProjectScanner.scan(root: root)
        #expect(library.files.map(\.name) == ["loose.3mf"])
        #expect(library.files.first?.isInCloudOnly == true)
        let hook = try #require(library.projects.first)
        #expect(hook.files.map(\.name) == ["hook.stl", "hook_0.2.gcode"])
        #expect(hook.files.map(\.isInCloudOnly) == [true, false])
        #expect(hook.files.first?.url == hook.url.appendingPathComponent("hook.stl"), "the URL is where the file will be")
    }

    @Test("Placeholder names", arguments: [
        (".a.stl.icloud", "a.stl"), (".icloud", nil), ("..icloud", nil), (".DS_Store", nil), ("a.stl", nil),
    ] as [(String, String?)])
    func placeholderNames(name: String, expected: String?) {
        #expect(Node.placeholderName(name) == expected)
    }

    @Test("Reading the top level, then each folder, gives the same library as a full scan")
    func progressive() throws {
        let root = try tree([
            "loose.stl",
            "Tools/Bracket/bracket.stl",
            "Tools/Hook/hook.gcode",
            "Decor/Vase/vase.3mf",
            "Empty/",
            "Code/.git/HEAD",
            "Code/sample.stl",
        ])
        defer { cleanUp(root) }
        let top = try ProjectScanner.TopLevel(root: root)
        #expect(top.folders.map(\.lastPathComponent) == ["Code", "Decor", "Empty", "Tools"])
        let partial = top.library(with: [])
        #expect(partial.files.map(\.name) == ["loose.stl"] && partial.groups.isEmpty)
        let results = top.folders.map { ProjectScanner.read(folder: $0) }
        #expect(!results.contains { !$0.isComplete })
        let full = try ProjectScanner.scan(root: root)
        #expect(top.library(with: results) == full)
        #expect(top.library(with: results).groups.map(\.name) == ["Decor", "Tools"], "the checkout and the empty folder are hidden")
    }

    @Test("Reading stops when asked, and below the depth limit")
    func stopping() throws {
        let root = try tree([
            "A/one.stl",
            "Deep/1/2/3/4/deep.stl",
        ])
        defer { cleanUp(root) }
        let stopped = ProjectScanner.read(folder: root.appendingPathComponent("A"), shouldStop: { true })
        #expect(!stopped.isComplete)
        let shallow = ProjectScanner.read(folder: root.appendingPathComponent("Deep"), limits: .init(maxDepth: 3))
        #expect(!shallow.isComplete)
        let deep = ProjectScanner.read(folder: root.appendingPathComponent("Deep"), limits: .init(maxDepth: 6))
        #expect(deep.isComplete)
        let top = try ProjectScanner.TopLevel(root: root)
        #expect(top.library(with: [deep]).allProjects.map(\.name) == ["4"])
    }
}
