// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import ProjectFormat
import ProjectStore
import SwiftUI
import Testing
import UIKit
@testable import Forge

@Suite("A project's page", .serialized) @MainActor
struct LibraryProjectPageTests {
    /// A draft saved with sizes and no model has no files, and Files stood over nothing
    /// (h3ckman/forge-ios#412).
    @Test("A project without files has no empty section")
    func noSectionIsEmpty() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Wall Hook \(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: url) }
        let session = CaptureSession(tier: .onDevice)
        session.add(DimensionReading(valueMM: 45, source: .typed), label: "Overall width")
        let capture = url.appendingPathComponent("\(ProjectLayout.capturesFolder)/2026-12-22T1724", isDirectory: true)
        try FileManager.default.createDirectory(at: capture, withIntermediateDirectories: true)
        try JSONEncoder.forge.encode(session.record).write(to: capture.appendingPathComponent(CaptureRecord.fileName))

        let details = LibraryDetails()
        let project = Project(url: url, name: "Wall Hook", files: [], isForgeProject: true)
        await details.load([project]) { _ in .chosenFolder(url) }
        try #require(details.details[url]?.captures.count == 1)

        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: ProjectPageHost(project: project).environment(details)
            .environment(AppRouter.shared).environment(CreateFlow()).environment(\.drawsLibraryThumbnails, false))
        window.isHidden = false
        defer { window.isHidden = true }
        try await Snapshot.frames(5)

        let list = try #require(Self.list(in: window))
        let rows = (0..<list.numberOfSections).map { list.numberOfItems(inSection: $0) }
        #expect(rows.count > 1 && !rows.contains(0), "rows in each section: \(rows)")
    }

    /// iCloud can bring a draft's capture after Library listed its project.
    @Test("The page finds a capture that arrived after the project was listed")
    func readsAfresh() async throws {
        let draft = try SavedDraftProject()
        defer { draft.remove() }
        let captures = draft.project.appendingPathComponent("captures"), later = draft.base.appendingPathComponent("captures")
        try FileManager.default.moveItem(at: captures, to: later)
        let details = LibraryDetails()
        let project = Project(url: draft.project, name: "First Name", files: [], isForgeProject: true)
        await details.load([project]) { _ in draft.location }
        try #require(details.details[draft.project]?.holdsCapture == false)
        try FileManager.default.moveItem(at: later, to: captures)

        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: ProjectPageHost(project: project).environment(details)
            .environment(AppRouter.shared).environment(CreateFlow()).environment(\.drawsLibraryThumbnails, false))
        window.isHidden = false
        defer { window.isHidden = true }
        for _ in 0..<50 where details.details[draft.project]?.holdsCapture == false { try await Snapshot.frames(2) }
        #expect(details.details[draft.project]?.holdsCapture == true)
    }

    private static func list(in view: UIView) -> UICollectionView? {
        (view as? UICollectionView) ?? view.subviews.lazy.compactMap { list(in: $0) }.first
    }
}

private struct ProjectPageHost: View {
    let project: Project
    @State private var path = NavigationPath()
    @State private var info: Forge.LibraryItem?

    var body: some View {
        NavigationStack(path: $path) {
            LibraryProjectPageView(project: project, store: .shared, printers: PrinterLibrary(records: []), path: $path, info: $info)
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}
