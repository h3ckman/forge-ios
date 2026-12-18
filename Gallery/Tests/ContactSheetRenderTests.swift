// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Foundation
import SwiftUI
import Testing
import UIKit
@testable import Gallery

/// The folder `CONTACT_SHEETS_OUT` names, if any.
private let contactSheetsOut: URL? = ProcessInfo.processInfo.environment["CONTACT_SHEETS_OUT"]
    .flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0) }

/// Pictures for the design baseline's contact sheets (`tools/contact-sheets/`), drawn only when
/// `CONTACT_SHEETS_OUT` names a folder (pass `TEST_RUNNER_CONTACT_SHEETS_OUT=<folder>` to
/// `xcodebuild test`). They're for the report, not test references: nothing is compared. Each
/// entry's default variant and state, in what the committed matrix doesn't draw: iPad in Dark,
/// iPad in Light where the matrix has no iPad picture, and iPhone at the largest accessibility
/// text size. `manifest.json` lists the entries in registry order with their section.
@Suite("Contact sheet pictures", .serialized, .enabled(if: contactSheetsOut != nil))
@MainActor struct ContactSheetRenderTests {
    nonisolated static var out: URL? { contactSheetsOut }

    struct Picture: CustomTestStringConvertible, Sendable {
        let entry: String
        let environment: SnapshotEnvironment
        var testDescription: String { "\(entry)--\(environment.name)" }

        /// The file the picture is written to: the matrix's naming, in the default variant and state.
        var fileName: String {
            let entry = Registry.entry(entry)
            let variant = entry?.defaultVariant.id ?? ""
            let state = entry?.defaultState.rawValue ?? ""
            return "\(self.entry)--\(variant)--\(state)--\(environment.name).png"
        }
    }

    nonisolated static let iPadDark = SnapshotEnvironment(name: "ipad-dark", ipad: true, dark: true)
    nonisolated static let iPhoneAX = SnapshotEnvironment(name: "iphone-ax5", textSize: .accessibility5)

    nonisolated static var pictures: [Picture] {
        let committed = Set(SnapshotCase.matrix().map(\.name))
        return Registry.snapshotted.flatMap { entry -> [Picture] in
            let base = "\(entry.id)--\(entry.defaultVariant.id)--\(entry.defaultState.rawValue)--"
            var environments: [SnapshotEnvironment] = []
            if entry.platforms.contains(.iPad) {
                if !committed.contains(base + SnapshotEnvironment.iPadLight.name) { environments.append(.iPadLight) }
                environments.append(iPadDark)
            }
            if entry.platforms.contains(.iPhone) { environments.append(iPhoneAX) }
            return environments.map { Picture(entry: entry.id, environment: $0) }
        }
    }

    @Test func manifest() throws {
        let out = try #require(Self.out)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let entries = Registry.snapshotted.map { entry in
            [
                "id": entry.id,
                "name": String(localized: entry.name),
                "section": String(localized: entry.group.name),
                "sectionOrder": String(EntryGroup.allCases.firstIndex(of: entry.group) ?? 0),
                "variant": entry.defaultVariant.id,
                "variantName": String(localized: entry.defaultVariant.name),
                "state": entry.defaultState.rawValue,
                "layer": "\(entry.layer)",
            ]
        }
        // The commit the pictures come from (`CONTACT_SHEETS_COMMIT`) and every file this run
        // draws, so the sheets can refuse a stale or partial folder.
        let document: [String: Any] = [
            "commit": ProcessInfo.processInfo.environment["CONTACT_SHEETS_COMMIT"] ?? "",
            "entries": entries,
            "files": Self.pictures.map(\.fileName),
        ]
        let data = try JSONSerialization.data(withJSONObject: document, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: out.appendingPathComponent("manifest.json"))
    }

    @Test(arguments: pictures)
    func draw(_ picture: Picture) async throws {
        let out = try #require(Self.out)
        let entry = try #require(Registry.entry(picture.entry))
        let environment = picture.environment
        let context = entry.context(variant: entry.defaultVariant, state: entry.defaultState)
        let content = entry.view(context).onStage(entry.stage)
            .environment(\.presentsOnAppear, true)
            .environment(\.isGallerySnapshot, true)
            .motionPolicy(speed: 0, reduced: false)
            .environment(\.dynamicTypeSize, environment.textSize)
            .environment(\.workspaceLayout, environment.ipad ? .expanded : .compact)
            .galleryLook(environment.look)
        let view = ZStack {
            Backdrop(entry.backdrop)
            content
        }
        .ignoresSafeArea(entry.stage.isScreen ? [] : .all)
        let image = try await Snapshot.render(view, size: GallerySnapshotTests.size(of: content, for: entry, in: environment),
                                              regular: environment.ipad, dark: environment.dark,
                                              tint: environment.look.tint.map(UIColor.init), scale: 1)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        try #require(image.pngData()).write(to: out.appendingPathComponent(picture.fileName))
    }
}
