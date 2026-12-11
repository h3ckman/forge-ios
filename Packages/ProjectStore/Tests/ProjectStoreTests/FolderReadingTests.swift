// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import ProjectFormat
import ProjectStore

/// A projects folder shaped like a real one that never finished loading (forge-ios#62): nine
/// top-level folders and an STL, groups of projects several levels deep, a firmware checkout
/// with thousands of files, multi-gigabyte files, unreadable files, and iCloud placeholders.
enum ReproductionFolder {
    static func make() throws -> URL {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("repro-\(UUID().uuidString)/3D Printing")
        func file(_ path: String, size: Int64 = 64, readable: Bool = true) throws {
            let url = root.appendingPathComponent(path)
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            fm.createFile(atPath: url.path, contents: nil)
            let handle = try FileHandle(forWritingTo: url)
            try handle.truncate(atOffset: UInt64(size))  // sparse: big without writing it
            try handle.close()
            if !readable { try fm.setAttributes([.posixPermissions: 0o000], ofItemAtPath: url.path) }
        }
        try file("Benchy.stl", size: 11_000_000)
        for category in ["Tools", "Household", "Garden", "Gifts", "Cosplay", "Printer Parts"] {
            for project in 1...6 {
                let base = "\(category)/\(category) project \(project)"
                try file("\(base)/stl/part a.stl", size: 3_000_000_000)
                try file("\(base)/v1/part a_0.2mm_PLA.gcode", size: 40_000_000)
                try file("\(base)/v2 taller/part a_0.2mm_PLA.gcode", readable: false)
                try file("\(base)/images/photo.jpg")
                try file("\(base)/.part b.stl.icloud")
            }
        }
        try file("Archive/2024/Old/Deeper/Still/Here/very old.stl")
        try file("Firmware/Marlin/platformio.ini")
        for n in 0..<1000 { try file("Firmware/Marlin/Marlin/src/module\(n % 40)/file\(n).h") }
        try file("Firmware/Marlin/buildroot/share/sample.stl")
        try fm.createDirectory(at: root.appendingPathComponent("Videos"), withIntermediateDirectories: true)
        return root
    }

    static func remove(_ root: URL) {
        let fm = FileManager.default
        if let all = fm.enumerator(atPath: root.path) {
            for case let path as String in all {
                try? fm.setAttributes([.posixPermissions: 0o644], ofItemAtPath: root.appendingPathComponent(path).path)
            }
        }
        try? fm.removeItem(at: root.deletingLastPathComponent())
    }
}

@Suite("Reading the projects folder")
struct FolderReadingTests {
    @Test("The reproduction folder reads in seconds, from listings only")
    func reproduction() async throws {
        let root = try ReproductionFolder.make()
        defer { ReproductionFolder.remove(root) }
        let clock = ContinuousClock()
        let start = clock.now
        var updates: [FolderAccess.ScanUpdate] = []
        for try await update in FolderAccess.updates(.chosenFolder(root)) { updates.append(update) }
        let elapsed = clock.now - start
        #expect(elapsed < .seconds(5), "took \(elapsed)")

        let first = try #require(updates.first)
        #expect(first.library.files.map(\.name) == ["Benchy.stl"], "the root's own files come first")
        #expect(first.unread.count == 9)
        #expect(updates.count == 10, "one update per top-level folder")

        let last = try #require(updates.last)
        #expect(last.isComplete)
        let library = last.library
        #expect(Set(library.groups.map(\.name)) == ["Archive", "Cosplay", "Garden", "Gifts", "Household", "Printer Parts", "Tools"],
                "Firmware (a checkout) and Videos (nothing printable) are hidden")
        #expect(library.allProjects.count == 37)
        let project = try #require(library.groups.first { $0.name == "Tools" }?.projects.first)
        #expect(project.modelCount == 2 && project.gcodeCount == 2, "unreadable and placeholder files are listed")
        #expect(project.files.filter(\.isInCloudOnly).map(\.name) == ["part b.stl"])
        #expect(project.files.first { $0.name == "part a.stl" }?.size == 3_000_000_000, "sizes come from attributes")
    }

    @Test("Stopping the iteration stops the reading")
    func stopping() async throws {
        let root = try ReproductionFolder.make()
        defer { ReproductionFolder.remove(root) }
        var seen = 0
        for try await _ in FolderAccess.updates(.chosenFolder(root), parallel: 1) {
            seen += 1
            if seen == 2 { break }
        }
        #expect(seen == 2)
    }

    @Test("A root that can't be listed fails at once")
    func missingRoot() async {
        await #expect(throws: (any Error).self) {
            for try await _ in FolderAccess.updates(.chosenFolder(URL(fileURLWithPath: "/no/such/folder-\(UUID().uuidString)"))) {}
        }
    }
}
