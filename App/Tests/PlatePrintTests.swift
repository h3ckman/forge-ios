// SPDX-License-Identifier: AGPL-3.0-only
import PrinterKit
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// Printing from the plate: the real plate in a window, its inspector on the Print page and on
/// Before Printing, with a printer that's only in the test (forge D-17, h3ckman/forge-ios#460).
@Suite("Printing from the plate", .serialized) @MainActor
struct PlatePrintTests {
    /// The arrangements whose inspector is in the plate's own window: an iPad's column and the panel
    /// of a phone on its side. An upright phone's is a sheet, which doesn't come up in a test's window.
    nonisolated static let sizes = [CGSize(width: 1194, height: 834), CGSize(width: 956, height: 440)]

    // MARK: The connection

    @Test("From the plate, Before Printing stays connected, follows the printer and can start the print", arguments: sizes)
    func plateToBeforePrinting(size: CGSize) async throws {
        let plate = try await OpenPlate(size: size)
        defer { plate.close() }
        try await plate.showPrintPage()
        plate.handOff.showBeforePrinting()
        try await plate.settle { plate.title == "Before Printing" }
        #expect(plate.title == "Before Printing")
        #expect(plate.store.link == .connected)
        #expect(await plate.printer.connectionState == .connected)

        await plate.printer.report(.printingWarm)
        try await plate.settle { plate.store.snapshot.job?.state == .printing }
        #expect(plate.preflight.isBlocked, "the printer is printing something else")
        await plate.printer.report(.idleCold)
        try await plate.settle { plate.store.snapshot.job?.state == .idle }
        #expect(plate.clearance(confirmed: []) == nil, "the person's checks are still to tick")

        let clearance = try #require(plate.clearance(confirmed: Set(plate.preflight.needsPerson)))
        let route = try #require(plate.beforePrinting?.route)
        let result = try #require(await plate.store.uploadAndPrint(route.data, filename: route.filename, clearance: clearance))
        #expect(result.printStarted)
        #expect(await plate.printer.started == [plate.model.gcodeFilename])
        #expect(await plate.printer.contents == [try plate.slicedFile()])
    }

    @Test("Going back from the Print page hangs up", arguments: sizes)
    func backHangsUp(size: CGSize) async throws {
        let plate = try await OpenPlate(size: size)
        defer { plate.close() }
        try await plate.showPrintPage()
        plate.model.inspectorPath = []
        try await plate.settle { plate.store.link == .idle }
        #expect(plate.store.link == .idle)
        #expect(await plate.printer.connectionState == .disconnected)
    }

    @Test("Closing the plate while Before Printing is open hangs up", arguments: sizes)
    func closingThePlateHangsUp(size: CGSize) async throws {
        let plate = try await OpenPlate(size: size)
        defer { plate.close() }
        try await plate.showPrintPage()
        plate.handOff.showBeforePrinting()
        try await plate.settle { plate.title == "Before Printing" }
        #expect(plate.store.link == .connected)
        plate.cover.isShown = false
        try await plate.settle { plate.store.link == .idle }
        #expect(plate.store.link == .idle)
        #expect(await plate.printer.connectionState == .disconnected)
    }

    @Test("Closing the inspector while Before Printing is open hangs up, and opening it connects again", arguments: sizes)
    func closingTheInspectorHangsUp(size: CGSize) async throws {
        let plate = try await OpenPlate(size: size)
        defer { plate.close() }
        try await plate.showPrintPage()
        plate.handOff.showBeforePrinting()
        try await plate.settle { plate.title == "Before Printing" }
        #expect(plate.store.link == .connected)
        try plate.pressInspectorButton()
        try await plate.settle { plate.store.link == .idle }
        #expect(plate.store.link == .idle)
        #expect(await plate.printer.connectionState == .disconnected)
        try plate.pressInspectorButton()
        try await plate.settle { plate.store.link == .connected }
        #expect(plate.store.link == .connected)
    }

    // MARK: The slice on screen

    @Test("After a second slice, Print, Upload Only, Save and Share use the new G-code")
    func secondSliceIsHandedOver() async throws {
        let plate = try await OpenPlate(size: Self.sizes[0])
        defer { plate.close() }
        try await plate.showPrintPage()
        let first = try plate.slicedFile()
        plate.model.addTestCube()
        await plate.slice()
        let second = try plate.slicedFile()
        try #require(first != second)
        try await plate.settle { plate.handOff.data == second }

        await plate.handOff.upload()
        #expect(await plate.printer.contents == [second])

        let folder = FileManager.default.temporaryDirectory.appending(path: "save-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        await plate.handOff.save(to: folder)
        let saved = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        #expect(try saved.map { try Data(contentsOf: $0) } == [second])

        let shared = try #require(plate.handOff.shareable)
        #expect(shared.lastPathComponent == plate.model.gcodeFilename)
        #expect(try Data(contentsOf: shared) == second)

        plate.handOff.showBeforePrinting()
        #expect(plate.beforePrinting?.route.data == second)
    }

    @Test("While the plate has changed since the slice, nothing is uploaded or saved")
    func changedPlateHandsOverNothing() async throws {
        let plate = try await OpenPlate(size: Self.sizes[0])
        defer { plate.close() }
        try await plate.showPrintPage()
        plate.model.addTestCube()
        await plate.handOff.upload()
        #expect(await plate.printer.uploaded.isEmpty)
        #expect(plate.handOff.status == plate.model.printBlocker, "it says why")
        plate.handOff.showBeforePrinting()
        #expect(plate.beforePrinting == nil)

        await plate.slice()
        try await plate.settle { plate.handOff.data != nil }
        #expect(plate.handOff.status == nil, "the words were about the earlier slice")
    }

    @Test("Opened on a changed plate, the page connects by itself after the next slice")
    func connectsAfterSlicingAgain() async throws {
        let plate = try await OpenPlate(size: Self.sizes[0], connected: false)
        defer { plate.close() }
        plate.model.addTestCube()
        try #require(plate.model.printBlocker != nil)
        plate.model.show(.handOff)
        try await plate.frames(10)
        #expect(plate.store.link == .idle)
        await plate.slice()
        try await plate.settle { plate.store.link == .connected && plate.handOff.data != nil }
        #expect(plate.store.link == .connected)
        #expect(plate.handOff.data == (try plate.slicedFile()))
    }

    // MARK: Before Printing and the plate behind it

    @Test("A plate changed or sliced again behind Before Printing blocks the start")
    func changedPlateBlocksTheStart() async throws {
        let plate = try await OpenPlate(size: Self.sizes[0])
        defer { plate.close() }
        try await plate.showPrintPage()
        plate.handOff.showBeforePrinting()
        let gcode = try #require(plate.beforePrinting?.gcode)
        #expect(plate.handOff.startBlocker(for: gcode) == nil)

        plate.model.addTestCube()
        #expect(plate.handOff.startBlocker(for: gcode) == plate.model.printBlocker)
        #expect(plate.handOff.startBlocker(for: gcode) != nil)

        await plate.slice()
        try #require(plate.model.printBlocker == nil, "the new slice can be printed")
        #expect(plate.handOff.startBlocker(for: gcode) != nil, "but this page is for the earlier one")
    }

    @Test("A start for a changed plate or an earlier slice is refused, whoever asks")
    func blockedStartIsRefused() async throws {
        let plate = try await OpenPlate(size: Self.sizes[0])
        defer { plate.close() }
        let start = try await plate.readyToStart()
        plate.model.addTestCube()
        await start()
        await plate.slice()
        await start()
        #expect(await plate.printer.uploaded.isEmpty)
        #expect(await plate.printer.started.isEmpty)
    }

    @Test("Start Print waits until the G-code check has answered")
    func startWaitsForTheCheck() async throws {
        let checker = SlowChecker()
        let plate = try await OpenPlate(size: Self.sizes[0], checker: checker)
        defer { plate.close() }
        let start = try await plate.readyToStart()
        let gcode = try #require(plate.beforePrinting?.gcode)
        #expect(plate.model.printBlocker == nil, "the Print page doesn't warn while the check runs")
        #expect(plate.handOff.startBlocker(for: gcode) != nil)
        await start()
        #expect(await plate.printer.started.isEmpty)

        await checker.answer()
        await plate.model.waitForSlice()
        #expect(plate.handOff.startBlocker(for: gcode) == nil)
        await start()
        #expect(await plate.printer.started == [plate.model.gcodeFilename])
    }

    // MARK: While a print is being started

    @Test("The inspector and the window's shape can't end a start that's under way", arguments: [nil, PrinterError.notConnected])
    func startOutlivesThePage(error: PrinterError?) async throws {
        let plate = try await OpenPlate(size: Self.sizes[0], startError: error)
        defer { plate.close() }
        let start = try await plate.readyToStart()
        await plate.printer.holdUploads()
        let starting = Task { await start() }
        try await plate.settle { plate.handOff.start.isStarting }
        try plate.pressInspectorButton()
        try await plate.frames(10)
        #expect(plate.title == "Before Printing", "the page stays")
        try await plate.resize(to: Self.sizes[1])
        #expect(plate.title == "Before Printing", "on its side too")
        #expect(plate.handOff.start.isStarting)
        #expect(plate.store.link == .connected)

        await plate.printer.letUploadsGo()
        await starting.value
        try await plate.frames(10)
        #expect(await plate.printer.uploaded.count == 1)
        if error == nil {
            #expect(await plate.printer.started == [plate.model.gcodeFilename])
            #expect(plate.handOff.start.phase == .started || plate.handOff.start.phase == .startedWithPrimer)
        } else {
            #expect(await plate.printer.started.isEmpty)
            #expect(plate.title == "Before Printing")
            guard case .failed = plate.handOff.start.phase else { Issue.record("no failure: \(plate.handOff.start.phase)"); return }
        }
    }

    @Test("A second tap on Start Print, once the first has started the print, prints nothing more")
    func startsOnce() async throws {
        let plate = try await OpenPlate(size: Self.sizes[0])
        defer { plate.close() }
        let start = try await plate.readyToStart()
        await start()
        await start()
        #expect(await plate.printer.started == [plate.model.gcodeFilename])
    }

    @Test("A flow that closes during a start hangs up once the start has its answer", arguments: sizes)
    func closedFlowHangsUpAfterTheStart(size: CGSize) async throws {
        let plate = try await OpenPlate(size: size)
        defer { plate.close() }
        let start = try await plate.readyToStart()
        await plate.printer.holdUploads()
        let starting = Task { await start() }
        try await plate.settle { plate.handOff.start.isStarting }
        plate.cover.isShown = false
        try await plate.frames(60)
        #expect(plate.store.link == .connected)
        #expect(await plate.printer.connectionState == .connected)

        await plate.printer.letUploadsGo()
        await starting.value
        #expect(await plate.printer.started == [plate.model.gcodeFilename])
        try await plate.settle { plate.store.link == .idle }
        #expect(plate.store.link == .idle)
        #expect(await plate.printer.connectionState == .disconnected)
    }

    // MARK: Messages

    @Test("An upload that ends after a new slice doesn't speak on the new slice's page")
    func uploadMessageStaysWithItsSlice() async throws {
        let plate = try await OpenPlate(size: Self.sizes[0])
        defer { plate.close() }
        try await plate.showPrintPage()
        await plate.printer.holdUploads()
        let uploading = Task { await plate.handOff.upload() }
        try await plate.settle { plate.handOff.isWorking }
        plate.model.addTestCube()
        await plate.slice()
        try await plate.settle { plate.handOff.data != nil }
        await plate.printer.letUploadsGo()
        await uploading.value
        #expect(plate.handOff.status == nil)
    }

    @Test("An earlier slice that can't be read doesn't put its error on the new one's page")
    func readErrorStaysWithItsSlice() async throws {
        let plate = try await OpenPlate(size: Self.sizes[0])
        defer { plate.close() }
        try await plate.showPrintPage()
        let earlier = FileManager.default.temporaryDirectory.appending(path: "gone-\(UUID().uuidString).gcode")
        await plate.handOff.follow(.init(isOpen: true, gcode: earlier))
        #expect(plate.handOff.status == nil)
    }
}

/// A sliced plate, open in a window over a page of its own as the app opens it, with an idle printer
/// that's only in the test.
@MainActor
private final class OpenPlate {
    let model: WorkspaceModel
    let store = PrinterStore()
    let printer: TestPrinter
    let cover = Cover()
    let handOff: PlateHandOff
    private let window: UIWindow
    private let host: UIViewController

    @Observable final class Cover { var isShown = true }

    /// `connected`: the test's printer is already on the line, as the plate's own. Otherwise the
    /// plate connects demo mode's simulated printer by itself.
    /// `checker`: the G-code check, none by default; with a slow one the plate opens before it answers.
    /// `startError`: what the printer says to a start.
    init(size: CGSize, connected: Bool = true, checker: SlowChecker? = nil, startError: PrinterError? = nil) async throws {
        printer = TestPrinter(snapshot: .idleCold, startError: startError)
        var record = PrinterRecord.previewEnder
        record.connection = .init(connector: .demo, address: "")
        model = .test(slicer: FakeSlicer(profiles: SlicingTests.orcaLike), printer: record, checker: checker)
        handOff = PlateHandOff(model: model, store: store)
        await model.loadProfiles()
        model.addTestCube()
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        host = UIHostingController(rootView: Host(cover: cover, handOff: handOff).appStores())
        fit(size)
        if checker == nil {
            await slice()
        } else {
            model.startSlice()
            try await settle { self.model.isChecking }
        }
        try #require(model.printBlocker == nil)
        if connected {
            store.attach(printer, address: "", as: record)
            try await settle { self.store.link == .connected && self.store.snapshot.firmware == .ready }
            try #require(store.link == .connected)
        }
        window.rootViewController = host
        window.isHidden = false
        try await frames(10)
    }

    func close() {
        window.rootViewController = nil
        window.isHidden = true
    }

    func slice() async {
        model.startSlice()
        await model.waitForSlice()
    }

    /// The bytes of the slice the plate shows.
    func slicedFile() throws -> Data { try Data(contentsOf: #require(model.result?.gcode)) }

    func showPrintPage() async throws {
        model.show(.handOff)
        try await settle { self.title == "Print" && self.handOff.data != nil }
        try #require(title == "Print")
        try #require(handOff.data != nil)
        try #require(store.link == .connected)
    }

    /// Opens Before Printing and ticks every check. What it returns is a tap on Start Print there.
    func readyToStart() async throws -> @MainActor () async -> Void {
        try await showPrintPage()
        handOff.showBeforePrinting()
        try await settle { self.title == "Before Printing" }
        let (route, gcode) = try #require(beforePrinting)
        let clearance = try #require(preflight.clearance(confirmed: Set(preflight.needsPerson)))
        return { [handOff] in await handOff.start(route, gcode: gcode, clearance: clearance) }
    }

    /// Gives the window another size, as turning a phone does.
    func resize(to size: CGSize) async throws {
        window.frame = CGRect(origin: .zero, size: size)
        fit(size)
        try await frames(20)
    }

    private func fit(_ size: CGSize) {
        host.traitOverrides.horizontalSizeClass = size.height < 480 ? .compact : .regular
        host.traitOverrides.verticalSizeClass = size.height < 480 ? .compact : .regular
    }

    /// The checks Before Printing shows.
    var preflight: Preflight {
        store.preflight(machine: model.printer?.machine, hardware: model.printer?.hardware,
                        requirements: beforePrinting?.route.requirements ?? PrintRequirements())
    }

    func clearance(confirmed: Set<PreflightCheck.ID>) -> Clearance? {
        PreflightView.clearance(from: preflight, confirmed: confirmed, blocker: beforePrinting.flatMap { handOff.startBlocker(for: $0.gcode) })
    }

    var beforePrinting: (route: PreflightRoute, gcode: URL)? {
        if case .beforePrinting(let route, let gcode)? = model.inspectorPath.last { (route, gcode) } else { nil }
    }

    /// The title of the page on top of the inspector's stack, as UIKit shows it.
    var title: String? {
        let titles = Self.controllers(under: host).compactMap { ($0 as? UINavigationController)?.topViewController?.navigationItem.title }
        return titles.first { $0 != model.title }
    }

    /// Presses the toolbar's Inspector button.
    func pressInspectorButton() throws {
        let bars = Self.controllers(under: host).compactMap { ($0 as? UINavigationController)?.topViewController?.navigationItem }
        let items = bars.flatMap { $0.trailingItemGroups.flatMap(\.barButtonItems) + ($0.rightBarButtonItems ?? []) }
        let names = items.map { "\($0.accessibilityIdentifier ?? "-") \($0.title ?? "-") \($0.accessibilityLabel ?? "-")" }
        let item = try #require(items.first { $0.accessibilityIdentifier == "plate.inspector" || $0.title == "Inspector" }, "in \(names)")
        if let action = item.primaryAction {
            action.performWithSender(item, target: nil)
        } else {
            _ = (item.target as? NSObject)?.perform(item.action, with: item)
        }
    }

    func frames(_ count: Int) async throws { try await Snapshot.frames(count) }

    /// Waits until `ready` holds, at most about three seconds; the test then checks what it needs.
    func settle(until ready: () -> Bool) async throws {
        for _ in 0..<150 where !ready() { try await Task.sleep(for: .milliseconds(20)) }
        try await frames(3)
    }

    private static func controllers(under root: UIViewController) -> [UIViewController] {
        var all = [root]
        for child in root.children { all += controllers(under: child) }
        if let presented = root.presentedViewController, presented.presentingViewController === root { all += controllers(under: presented) }
        return all
    }

    /// A page with the plate as its full-screen cover.
    private struct Host: View {
        @Bindable var cover: Cover
        let handOff: PlateHandOff

        var body: some View {
            Color.clear
                .fullScreenCover(isPresented: $cover.isShown) {
                    PlateEditorView(session: WorkspaceSession(model: handOff.model), keptPlates: KeptPlates.preview(), libraryFolder: nil,
                                    drawsCanvas: false, handOff: handOff)
                        .appStores()
                }
        }
    }
}
