// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import Testing
import UIKit
@testable import Gallery

/// The snapshot matrix, generated from the registry (`docs/gallery.md`, "The matrix"): every
/// native and kit entry's default variant in the five environments of the lean matrix, and
/// each of its other variants and states on iPhone in Light with the System theme. References
/// are `Snapshots/<entry>--<variant>--<state>--<environment>.png`.
@Suite("Gallery snapshots", .serialized) @MainActor struct GallerySnapshotTests {
    @Test(arguments: SnapshotCase.all)
    func entry(_ snapshot: SnapshotCase) async throws {
        let entry = try #require(Registry.entry(snapshot.entry))
        let variant = try #require(entry.variants.first { $0.id == snapshot.variant })
        let context = entry.context(variant: variant, state: snapshot.state)
        let environment = snapshot.environment
        let content = entry.view(context).padding(entry.stage.isScreen ? 0 : Tokens.Spacing.xl)
            .environment(\.presentsOnAppear, true)
            .environment(\.isGallerySnapshot, true)
            .environment(\.dynamicTypeSize, environment.textSize)
            .environment(\.workspaceLayout, environment.ipad ? .expanded : .compact)
            .tint(environment.thingforge ? Color(Tokens.Color.accent) : nil)
        // An inline entry is drawn the way its stage shows it, with no window around it: the
        // window's safe areas don't apply.
        let view = ZStack {
            Backdrop(entry.backdrop)
            content
        }
        .ignoresSafeArea(entry.stage.isScreen ? [] : .all)

        // Measured without the backdrop, which takes whatever height it's offered.
        let size = Self.size(of: content, for: entry, in: environment)
        // 1×: the matrix is hundreds of pictures, and a moved control still shows at that scale.
        let image = try await Snapshot.render(view, size: size, regular: environment.ipad, dark: environment.dark,
                                              increasedContrast: environment.increasedContrast, scale: 1)
        try Snapshot.assert(image, named: snapshot.name)
    }

    /// A whole-screen entry gets the device's window; anything else its stage: as tall as it
    /// wants to be, at least its minimum, unless it takes all the height it's offered (a list
    /// or form), when it gets a little more than its minimum.
    private static func size(of view: some View, for entry: GalleryEntry, in environment: SnapshotEnvironment) -> CGSize {
        if entry.stage.isScreen { return environment.ipad ? Snapshot.Layout.expanded.size : Snapshot.Layout.compact.size }
        let width = environment.ipad ? Snapshot.Layout.medium.size.width : Snapshot.Layout.compact.size.width
        var minimum = 220.0
        if case .inline(let height) = entry.stage { minimum = height }
        let offered = 3000.0
        let fitted = UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: width, height: offered)).height
        let floor = environment.textSize.isAccessibilitySize ? minimum * 1.6 : minimum
        let height = fitted >= offered - 1 ? floor : max(floor, fitted.rounded(.up))
        return CGSize(width: width, height: min(height, Snapshot.Layout.compact.size.height * 1.5))
    }
}

/// One of the matrix's five environments.
struct SnapshotEnvironment: Sendable {
    let name: String
    var ipad = false
    var dark = false
    var thingforge = true
    var textSize = DynamicTypeSize.large
    var increasedContrast = false

    static let iPhoneLightSystem = SnapshotEnvironment(name: "iphone-light-system", thingforge: false)
    static let iPhoneDark = SnapshotEnvironment(name: "iphone-dark", dark: true)
    static let iPadLight = SnapshotEnvironment(name: "ipad-light", ipad: true)
    static let iPhoneAX3 = SnapshotEnvironment(name: "iphone-ax3", textSize: .accessibility3)
    static let iPhoneDarkContrast = SnapshotEnvironment(name: "iphone-dark-contrast", dark: true, increasedContrast: true)

    static let lean: [SnapshotEnvironment] = [.iPhoneLightSystem, .iPhoneDark, .iPadLight, .iPhoneAX3, .iPhoneDarkContrast]
}

/// One picture in the matrix.
struct SnapshotCase: CustomTestStringConvertible, Sendable {
    let entry: String
    let variant: String
    let state: EntryState
    let environment: SnapshotEnvironment

    var name: String { "\(entry)--\(variant)--\(state.rawValue)--\(environment.name)" }
    var testDescription: String { name }

    /// Every case, from the registry: the default variant and state in each environment, then
    /// every other variant and state once.
    static var all: [SnapshotCase] {
        Registry.snapshotted.flatMap { entry -> [SnapshotCase] in
            let platforms = SnapshotEnvironment.lean.filter { entry.platforms.contains($0.ipad ? .iPad : .iPhone) }
            let main = platforms.map {
                SnapshotCase(entry: entry.id, variant: entry.defaultVariant.id, state: entry.defaultState, environment: $0)
            }
            let first = platforms.first ?? .iPadLight
            let variants = entry.variants.dropFirst().map {
                SnapshotCase(entry: entry.id, variant: $0.id, state: entry.defaultState, environment: first)
            }
            let states = entry.states.dropFirst().map {
                SnapshotCase(entry: entry.id, variant: entry.defaultVariant.id, state: $0, environment: first)
            }
            return main + variants + states
        }
    }
}
