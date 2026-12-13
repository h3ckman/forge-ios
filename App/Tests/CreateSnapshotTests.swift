// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import SwiftUI
import Testing
import UIKit
import ProjectFormat
@testable import Forge

/// Create's two pages (forge D-25; `docs/snapshot-tests.md`): the typing page, and the camera
/// page with the placeholder (there's no camera in the Simulator) in its states. The camera
/// page also snapshots compact height and medium, where its panel and controls move.
/// References live in `Snapshots/create-*.png`.
@Suite("Create snapshots", .serialized) @MainActor struct CreateSnapshotTests {
    nonisolated static let phone = Snapshot.Layout.compact.size

    @Test(arguments: Snapshot.Layout.screen)
    func typingPage(_ layout: Snapshot.Layout) async throws {
        let image = try await Snapshot.render(CreatePreviewHost(page: .typing), in: layout)
        try Snapshot.assert(image, named: "create-typing-\(layout.name)")
    }

    @Test(arguments: Snapshot.Layout.screen + [.compactHeight, .medium])
    func cameraPage(_ layout: Snapshot.Layout) async throws {
        let image = try await Snapshot.render(CreatePreviewHost(page: .camera), in: layout)
        try Snapshot.assert(image, named: "create-camera-\(layout.name)")
    }

    /// Before anything is typed: the question, the starter chips, the way to the camera.
    @Test func typingPageEmpty() async throws {
        let view = CreatePreviewHost(session: CaptureSession(), page: .typing)
        let image = try await Snapshot.render(view, size: Self.phone, regular: false)
        try Snapshot.assert(image, named: "create-typing-empty")
    }

    /// The typing page follows the system appearance.
    @Test func typingPageDark() async throws {
        let view = CreatePreviewHost(page: .typing)
        let image = try await Snapshot.render(view, size: Self.phone, regular: false, dark: true)
        try Snapshot.assert(image, named: "create-typing-dark")
    }

    /// Scan's photo mode (E4) at every layout class: the *Macro* badge, the lens choice with
    /// 1× chosen, and a focus square locked ("AE/AF Lock").
    @Test(arguments: cases)
    func cameraScanPhotoMode(_ c: WorkspaceSnapshotTests.Case) async throws {
        let controls = PhotoControls(lenses: PhotoLensHardware.proWithLiDAR.lenses, isMacroActive: true)
        let point = CGPoint(x: c.size.width * 0.35, y: c.size.height * 0.55)
        let view = CreatePreviewHost(goal: .scan, photoControls: controls, focusMark: FocusMark(point: point, locked: true))
            .environment(\.dynamicTypeSize, c.accessibilityText ? .accessibility3 : .large)
        let image = try await Snapshot.render(view, size: c.size, regular: c.regular)
        try Snapshot.assert(image, named: "create-camera-scan-lenses-\(c.name)")
    }

    /// The lens choice with 5× chosen and no macro, and a focus square that isn't locked.
    @Test func cameraScanFiveTimes() async throws {
        let controls = PhotoControls(lenses: PhotoLensHardware.proWithLiDAR.lenses, selected: .zoom(5))
        let view = CreatePreviewHost(goal: .scan, photoControls: controls,
                                     focusMark: FocusMark(point: CGPoint(x: 120, y: 420), locked: false))
        let image = try await Snapshot.render(view, size: Self.phone, regular: false)
        try Snapshot.assert(image, named: "create-camera-scan-five-times")
    }

    /// The warm-phone hint (E8) over Part's camera.
    @Test func phoneWarmHint() async throws {
        var conditions = CaptureConditions()
        conditions.pressure = CameraPressure(level: .serious, factors: .systemTemperature)
        let view = ZStack {
            Color(white: 0.2).ignoresSafeArea()
            HintPill(conditions: conditions, backend: .lidar, measuring: nil)
        }
        let image = try await Snapshot.render(view, size: CGSize(width: 393, height: 120), regular: false)
        try Snapshot.assert(image, named: "create-camera-hint-phone-warm")
    }

    /// Scan: Photos, the shutter and Walk around.
    @Test func cameraScan() async throws {
        let view = CreatePreviewHost(goal: .scan)
        let image = try await Snapshot.render(view, size: Self.phone, regular: false)
        try Snapshot.assert(image, named: "create-camera-scan")
    }

    /// On a phone the panel opens as a sheet, titled with the description.
    @Test func cameraPanel() async throws {
        let view = CreatePreviewHost(showsDetails: true)
        let image = try await Snapshot.render(view, size: Self.phone, regular: false)
        try Snapshot.assert(image, named: "create-camera-panel")
    }

    /// Full screen: the camera and the shutter, and the small button that restores.
    @Test func cameraFullScreen() async throws {
        let view = CreatePreviewHost(fullScreen: true)
        let image = try await Snapshot.render(view, size: Self.phone, regular: false)
        try Snapshot.assert(image, named: "create-camera-full-screen")
    }

    /// Measuring: the instruction, **+**, Done; the rest steps aside.
    @Test func cameraMeasuring() async throws {
        let view = CreatePreviewHost(measuring: true)
        let image = try await Snapshot.render(view, size: Self.phone, regular: false)
        try Snapshot.assert(image, named: "create-camera-measuring")
    }

    /// A LiDAR reading too uncertain to use says so, and asks for a typed value.
    @Test func namingATooUncertainMeasurement() async throws {
        let session = CaptureSession.sample()
        session.pendingMeasurement = .init(valueMM: 23.7, toleranceMM: 10)
        let view = DimensionEntrySheet(session: session, entry: .naming)
        let image = try await Snapshot.render(view, size: Self.phone, regular: false, dark: true)
        try Snapshot.assert(image, named: "create-naming-too-uncertain")
    }
}
