// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import ForgeUI

/// The app's snapshots, drawn with the shared helper (`TestSupport/Snapshot.swift`) in a window
/// tinted with the app's AccentColor, as `.appAppearance(_:)` tints the app's real windows.
/// Without it, what UIKit draws in the snapshot's window takes iOS's blue (forge-ios#358).
enum AppSnapshot {
    /// The asset catalog's AccentColor, from the app the tests run in.
    @MainActor static var accent: UIColor? { UIColor(named: "AccentColor", in: .main, compatibleWith: nil) }

    /// `Snapshot.assert(_:named:)` by the app's check, `.strict`, which a changed color, a
    /// swapped row or a missing line of text fails (h3ckman/forge-ios#407).
    @MainActor static func assert(_ image: UIImage, named name: String, file: StaticString = #filePath) throws {
        try Snapshot.assert(image, named: name, comparison: .strict, file: file)
    }

    /// `Snapshot.render(_:in:)`, in the accent's window.
    @MainActor static func render(_ view: some View, in layout: Snapshot.Layout, scrolledToEnd: Bool = false,
                                  until ready: @MainActor () -> Bool = { true },
                                  then step: (@MainActor (UIWindow) async throws -> Void)? = nil) async throws -> UIImage {
        let view = view
            .environment(\.workspaceLayout, layout.layout)
            .environment(\.dynamicTypeSize, layout.textSize)
        return try await render(view, size: layout.size, regular: layout.regular, dark: layout.dark,
                                increasedContrast: layout.increasedContrast, textSize: layout.textSize,
                                scrolledToEnd: scrolledToEnd, until: { _ in ready() }, then: step)
    }

    /// `Snapshot.render(_:size:regular:)`, in the accent's window.
    @MainActor static func render(_ view: some View, size: CGSize, regular: Bool, dark: Bool = false,
                                  increasedContrast: Bool = false, textSize: DynamicTypeSize? = nil, scrolledToEnd: Bool = false,
                                  timeout: Duration = .seconds(5),
                                  until ready: @MainActor (UIWindow) -> Bool = { _ in true },
                                  then step: (@MainActor (UIWindow) async throws -> Void)? = nil) async throws -> UIImage {
        // The kit's own motion stopped, as the Gallery's snapshots stop it: a breathing symbol or a
        // printing placeholder would otherwise be drawn wherever its loop happens to be.
        try await Snapshot.render(view.motionPolicy(speed: 0, reduced: false), size: size, regular: regular, dark: dark,
                                  increasedContrast: increasedContrast, textSize: textSize, tint: accent, scrolledToEnd: scrolledToEnd,
                                  timeout: timeout, until: ready, then: step)
    }
}
