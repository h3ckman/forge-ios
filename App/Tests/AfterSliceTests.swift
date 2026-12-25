// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore
import QuickLookThumbnailing
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// What a person meets right after a slice (h3ckman/forge-ios#461): the file's name as it leaves the
/// app, the slice on its project in Library, and pictures that fill their tile in Files.
@Suite("After a slice", .serialized) @MainActor
struct AfterSliceTests {
    // MARK: Names

    nonisolated private static let slice = "2026-12-24T1530_orcaslicer-2.5.4_0.20-standard_generic-pla"

    @Test("A slice leaves Library named after its project and settings")
    func namedAfterItsProject() async throws {
        let library = try TestLibrary()
        let cube = try library.file("Calibration Cube/slices/\(Self.slice)/model.gcode")
        let vase = try library.file("Twisted Vase/v2 taller/slices/\(Self.slice) 2/model.gcode")
        try library.file("Calibration Cube/cube.stl")
        try library.file("Twisted Vase/vase.stl")
        await library.store.refresh(force: true)

        #expect(library.store.leavingName(of: cube) == "Calibration Cube_orcaslicer-2.5.4_0.20-standard_generic-pla.gcode")
        #expect(library.store.leavingName(of: vase) == "Twisted Vase_orcaslicer-2.5.4_0.20-standard_generic-pla 2.gcode")
    }

    @Test("A slice in no project is named after the folder it was sliced in")
    func namedAfterItsFolder() {
        let url = URL(filePath: "/Prints/Hook/slices/\(Self.slice)/model.gcode")
        #expect(SliceFileName.leaving(url, project: nil) == "Hook_orcaslicer-2.5.4_0.20-standard_generic-pla.gcode")
    }

    @Test("G-code someone brought keeps its own name", arguments: [
        "Hook/hook_0.2mm_PLA.gcode", "Hook/model.gcode", "Hook/slices/model.gcode", "Hook/slices/My_Slice/model.gcode",
        "Hook/slices/\(Self.slice)/hook.gcode",
    ])
    func importedKeepsItsName(path: String) {
        let url = URL(filePath: "/Prints/\(path)")
        #expect(SliceFileName.leaving(url, project: "Hook") == url.lastPathComponent)
    }

    @Test("A model's name too long for a file name is shortened, and the slice's settings stay", arguments: ["模", "a", "👩‍👩‍👧"])
    func longNamesFit(character: String) {
        let title = String(repeating: character, count: 250)
        let name = SliceFileName.gcode(title: title, sliceFolder: Self.slice)
        #expect(name.utf8.count <= 255)
        #expect(name.hasPrefix(String(repeating: character, count: 5)))
        #expect(name.hasSuffix("_orcaslicer-2.5.4_0.20-standard_generic-pla.gcode"))
    }

    @Test("Library's Share and the G-code viewer's hand over a copy with that name")
    func sharedUnderThatName() async throws {
        let library = try TestLibrary()
        try library.file("Hook/hook.stl")
        let slice = try library.file("Hook/slices/\(Self.slice)/model.gcode")
        await library.store.refresh(force: true)
        let project = try #require(library.project("Hook"))
        let file = try #require(project.files.first { $0.kind == .gcode })
        let name = "Hook_orcaslicer-2.5.4_0.20-standard_generic-pla.gcode"

        let transfer = try #require(LibraryFileTransfer.of([file], store: library.store).first)
        let shared = try await transfer.staged()
        #expect(shared.lastPathComponent == name)
        #expect(try Data(contentsOf: shared) == Data(contentsOf: slice))

        let opened = OpenedGCode(url: file.url, location: library.store.location(of: file.url), name: library.store.leavingName(of: file.url))
        #expect(try await GCodeLoadState.shareable(opened).lastPathComponent == name)
        #expect(OpenedGCode(url: slice).name == "model.gcode", "handed over by another app")
    }

    // MARK: Library

    @Test("A finished slice shows on its project's open page, with its print time")
    func showsInLibrary() async throws {
        let library = try TestLibrary()
        let model = try library.file("Hook/hook.stl")
        await library.store.refresh(force: true)
        let folder = try #require(library.project("Hook")?.url)
        let details = LibraryDetails()
        let window = try Self.window(showing: ProjectPage(url: folder).environment(library.store).environment(details).appStores())
        defer { window.isHidden = true; window.rootViewController = nil }
        for _ in 0..<150 where details.details[folder] == nil { try await Task.sleep(for: .milliseconds(20)) }
        try #require(details.details[folder]?.prints.isEmpty == true)

        let workspace = WorkspaceModel.test(slicer: FakeSlicer(profiles: SlicingTests.orcaLike),
                                            destination: SliceDestination(location: library.store.saveLocation, modelFile: model))
        await workspace.loadProfiles()
        workspace.addTestCube()
        workspace.startSlice()
        await workspace.waitForSlice()
        try #require(workspace.savedFolder != nil)
        let duration = try #require(workspace.result?.duration)

        for _ in 0..<150 where details.details[folder]?.prints.isEmpty != false { try await Task.sleep(for: .milliseconds(20)) }
        #expect(library.project("Hook")?.gcodeCount == 1)
        #expect(details.details[folder]?.prints.values.map(\.duration) == [.seconds(duration)])
    }

    // MARK: Thumbnails

    /// Asked of Quick Look as Files asks, so the thumbnail extension itself draws it. The file's own
    /// picture is one flat color, which must reach every corner.
    @Test("A thumbnail fills its tile at the screen's scale", arguments: [1.0, 2, 3])
    func thumbnailFillsTheTile(scale: CGFloat) async throws {
        let library = try TestLibrary()
        let picture = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64), format: .init(for: .init(displayScale: 1))).pngData { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
        }.base64EncodedString()
        let lines = stride(from: 0, to: picture.count, by: 78).map { start in "; " + picture.dropFirst(start).prefix(78) }
        let text = (["; thumbnail begin 64x64 \(picture.count)"] + lines + ["; thumbnail end", "G1 X10 Y10 E1", ""]).joined(separator: "\n")
        let file = try library.file("tile-\(Int(scale)).gcode", Data(text.utf8))

        let request = QLThumbnailGenerator.Request(fileAt: file, size: CGSize(width: 90, height: 90), scale: scale, representationTypes: .thumbnail)
        let image = try await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).cgImage
        #expect(image.width == Int(90 * scale))
        let pixels = try Pixels(image)
        for (x, y) in [(0.1, 0.1), (0.9, 0.1), (0.1, 0.9), (0.9, 0.9), (0.5, 0.5)] {
            #expect(pixels.isRed(x, y), "at \(x), \(y) of the tile")
        }
    }

    private static func window(showing view: some View) throws -> UIWindow {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: view)
        window.isHidden = false
        return window
    }
}

/// The app's own folder and nothing else, read by a store of its own.
@MainActor
private final class TestLibrary {
    let root = FileManager.default.temporaryDirectory.appending(path: "after-\(UUID().uuidString)", directoryHint: .isDirectory)
    let store: ProjectsStore

    init() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let defaults = try #require(UserDefaults(suiteName: "after-\(UUID().uuidString)"))
        store = ProjectsStore(list: LibraryFolderList(defaults: defaults, appFolder: root, appFolderName: "Thingforge"),
                              defaults: defaults, samples: false)
    }

    @discardableResult
    func file(_ path: String, _ data: Data = Data("; test\n".utf8)) throws -> URL {
        let url = root.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
        return url
    }

    func project(_ name: String) -> Project? {
        guard case .loaded(let library) = store.state else { return nil }
        return library.allProjects.first { $0.name == name }
    }

    deinit { try? FileManager.default.removeItem(at: root) }
}

/// A project's page as Library pushes it.
private struct ProjectPage: View {
    let url: URL
    @State private var path = NavigationPath()
    @State private var info: Forge.LibraryItem?
    @Namespace private var zoom

    var body: some View {
        NavigationStack {
            LibraryDestinationView(page: .project(url), keptPlates: KeptPlates.preview(), printers: PrinterLibrary(records: []),
                                   path: $path, info: $info, zoom: zoom)
        }
        .environment(\.drawsLibraryThumbnails, false)
    }
}

/// An image's colors, by place.
private struct Pixels: CustomTestStringConvertible {
    var testDescription: String { "\(width) × \(height) pixels" }
    private let bytes: [UInt8]
    private let width: Int
    private let height: Int

    init(_ image: CGImage) throws {
        width = image.width
        height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let (width, height) = (width, height)
        try bytes.withUnsafeMutableBytes { buffer in
            let context = try #require(CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                                 space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        self.bytes = bytes
    }

    /// The pixel at a share of the width and height is opaque red.
    func isRed(_ x: Double, _ y: Double) -> Bool {
        let start = (Int(y * Double(height)) * width + Int(x * Double(width))) * 4
        return bytes[start] > 200 && bytes[start + 1] < 80 && bytes[start + 3] > 200
    }
}
