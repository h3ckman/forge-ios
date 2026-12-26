// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import CatalogKitApple
import Foundation
import PrinterKit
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
        #expect(SliceFileName.leaving(url, title: nil, project: nil) == "Hook_orcaslicer-2.5.4_0.20-standard_generic-pla.gcode")
    }

    @Test("G-code someone brought keeps its own name", arguments: [
        "Hook/hook_0.2mm_PLA.gcode", "Hook/model.gcode", "Hook/slices/model.gcode", "Hook/slices/My_Slice/model.gcode",
        "Hook/slices/\(Self.slice)/hook.gcode",
    ])
    func importedKeepsItsName(path: String) {
        let url = URL(filePath: "/Prints/\(path)")
        #expect(SliceFileName.leaving(url, title: "Hook", project: "Hook") == url.lastPathComponent)
    }

    @Test("A model's name too long for a file name is shortened, and the slice's settings stay", arguments: ["模", "a", "👩‍👩‍👧"])
    func longNamesFit(character: String) {
        let title = String(repeating: character, count: 250)
        let name = SliceFileName.gcode(title: title, sliceFolder: Self.slice)
        #expect(name.utf8.count <= 255)
        #expect(name.hasPrefix(String(repeating: character, count: 5)))
        #expect(name.hasSuffix("_orcaslicer-2.5.4_0.20-standard_generic-pla.gcode"))
    }

    /// `hook.stl` and `vase.stl` lie loose in the folder: at the top of a location, or beside projects.
    @Test("A loose model's slice leaves Library under the name it has on the plate", arguments: ["", "Prints/"])
    func looseModelsKeepTheirNames(folder: String) async throws {
        let library = try TestLibrary()
        let hook = try library.file("\(folder)hook.stl")
        let vase = try library.file("\(folder)vase.stl")
        try library.file("\(folder)Calibration Cube/cube.stl")

        let hookSlice = try await library.slice(hook, title: "hook")
        let vaseSlice = try await library.slice(vase, title: "vase")
        await library.store.refresh(force: true)

        #expect(hookSlice.plateName == "hook_fakeslicer-1.0_0.20-standard_generic-pla.gcode")
        #expect(try library.leavingName(of: hookSlice.gcode) == hookSlice.plateName)
        #expect(try library.leavingName(of: vaseSlice.gcode) == vaseSlice.plateName)
    }

    @Test("The only model at the top of a location gives its slice its name")
    func onlyModelInALocation() async throws {
        let library = try TestLibrary()
        let slice = try await library.slice(library.file("hook.stl"), title: "hook")
        await library.store.refresh(force: true)
        #expect(try library.leavingName(of: slice.gcode) == slice.plateName)
    }

    @Test("A slice recorded without a title is named after its project")
    func olderRecordsRead() async throws {
        let library = try TestLibrary()
        let slice = try await library.slice(library.file("Hook/hook.stl"), title: "hook")
        let file = slice.gcode.deletingLastPathComponent().appending(path: "slice.json")
        var record = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        record["title"] = nil
        try JSONSerialization.data(withJSONObject: record).write(to: file)
        await library.store.refresh(force: true)

        #expect(throws: Never.self) { try JSONDecoder.forge.decode(SliceRecord.self, from: Data(contentsOf: file)) }
        #expect(try library.leavingName(of: slice.gcode) == "Hook_fakeslicer-1.0_0.20-standard_generic-pla.gcode")
    }

    @Test("Save takes a title that isn't a file name as it stands", arguments: [
        (".hook", "hook"), (" ..hook", "hook"), ("hook\\vase", "hook-vase"), ("hook/vase", "hook-vase"), ("...", ""),
    ])
    func savedWithAnyTitle(title: String, saved: String) async throws {
        let library = try TestLibrary()
        let slice = try await library.slice(library.file("hook.stl"), title: title)
        await library.store.refresh(force: true)
        let name = "\(saved)_fakeslicer-1.0_0.20-standard_generic-pla.gcode"
        for (way, leaving) in [("plate", slice.plateName), ("library", try library.leavingName(of: slice.gcode))] {
            let folder = library.root.appending(path: "card-\(way)", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let result = try await ExportConnection(folder: folder).upload(Data("; test\n".utf8), filename: leaving)
            #expect(result.file.path == name, "from the \(way)")
        }
    }

    /// The example is a record the app reads and writes back whole, in keys the schema has.
    @Test("The slice record in spec/ is the app's")
    func recordMatchesItsSpec() throws {
        let spec = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../spec")
        let example = try Data(contentsOf: spec.appending(path: "examples/slice.json"))
        let keys = try Self.keys(example)
        #expect(try Self.keys(JSONDecoder.forge.decode(SliceRecord.self, from: example).encoded()) == keys)

        let schema = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: spec.appending(path: "slice.schema.json"))) as? [String: Any])
        let properties = try #require(schema["properties"] as? [String: Any])
        #expect(keys.isSubset(of: properties.keys))
        #expect(try #require(schema["required"] as? [String]).contains("title") == false, "older records have none")
    }

    private static func keys(_ json: Data) throws -> Set<String> {
        Set(try #require(try JSONSerialization.jsonObject(with: json) as? [String: Any]).keys)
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

    /// Search's landing counts a scan that's only sizes from the project's details, which it read
    /// once per project and never again.
    @Test("Search reads a project again once it has more files")
    func searchReadsAProjectAgain() async throws {
        let library = try TestLibrary()
        try library.file("Hook/hook.stl")
        await library.store.refresh(force: true)
        let folder = try #require(library.project("Hook")?.url)
        let details = LibraryDetails()
        let window = try Self.window(showing: SearchPage(projects: library.store).environment(details).appStores())
        defer { window.isHidden = true; window.rootViewController = nil }
        for _ in 0..<150 where details.details[folder] == nil { try await Task.sleep(for: .milliseconds(20)) }
        try #require(details.details[folder]?.captures.isEmpty == true)

        let scan = try JSONEncoder.forge.encode(CaptureSession(tier: .onDevice).record)
        try library.file("Hook/captures/2026-12-25T1200/\(CaptureRecord.fileName)", scan)
        try library.file("Hook/hook v2.stl")
        await library.store.refresh(force: true)

        for _ in 0..<150 where details.details[folder]?.captures.isEmpty != false { try await Task.sleep(for: .milliseconds(20)) }
        #expect(details.details[folder]?.captures.count == 1)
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
        try #require(image.width == Int(90 * scale), """
            A white page instead means iOS's own thumbnailer answered: after many installs its service can lose the app's \
            extension. Restart the simulator.
            """)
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

    /// Slices a plate with this title, opened from `model`, into the folder beside it: the saved
    /// G-code, and the name it leaves the plate under.
    func slice(_ model: URL, title: String) async throws -> (gcode: URL, plateName: String) {
        let workspace = WorkspaceModel.test(title: title, slicer: FakeSlicer(profiles: SlicingTests.orcaLike),
                                            destination: SliceDestination(location: store.saveLocation, modelFile: model))
        await workspace.loadProfiles()
        workspace.addTestCube()
        workspace.startSlice()
        await workspace.waitForSlice()
        let folder = try #require(workspace.savedFolder)
        return (folder.appending(path: "model.gcode"), workspace.gcodeFilename)
    }

    /// The name Library gives the G-code, which the scan has to have found.
    func leavingName(of gcode: URL) throws -> String {
        guard case .loaded(let library) = store.state else { throw CocoaError(.fileReadUnknown) }
        let files = library.allLooseFiles + library.allProjects.flatMap(\.files)
        let file = try #require(files.first { LibraryFolder.path(of: $0.url) == LibraryFolder.path(of: gcode) })
        return store.leavingName(of: file.url)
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

/// Search before anything is typed, on a library's own projects.
private struct SearchPage: View {
    let projects: ProjectsStore
    @State private var text = ""
    @State private var router = AppRouter()
    @State private var model = DiscoverModel(savedFile: nil, projects: { [] })
    @State private var sites = DiscoverSites(config: CatalogSiteConfig(), tokens: MemorySiteTokenStore(),
                                             defaults: UserDefaults(suiteName: "after-a-slice-search") ?? .standard)
    @State private var request = DiscoverSourcesRequest()

    var body: some View {
        NavigationStack {
            SearchPageView(text: $text, model: model, router: router, sites: sites, sourcesRequest: request, projects: projects,
                           printers: PrinterLibrary(records: []))
        }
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
