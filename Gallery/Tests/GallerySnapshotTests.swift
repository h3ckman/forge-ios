// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import Testing
import UIKit
@testable import Gallery

/// The snapshot matrix, generated from the registry (`docs/gallery.md`, "The matrix"): every
/// native and kit entry's default variant in the five environments of the lean matrix, and
/// each of its other variants and states on iPhone in Light with the System theme (on iPad for
/// an iPad-only variant). References
/// are `Snapshots/<entry>--<variant>--<state>--<environment>.png`.
@Suite("Gallery snapshots", .serialized) @MainActor struct GallerySnapshotTests {
    @Test(arguments: SnapshotCase.all)
    func entry(_ snapshot: SnapshotCase) async throws {
        let entry = try #require(Registry.entry(snapshot.entry))
        let variant = try #require(entry.variants.first { $0.id == snapshot.variant })
        let context = entry.context(variant: variant, state: snapshot.state)
        let environment = snapshot.environment
        let content = entry.view(context).onStage(entry.stage)
            .environment(\.presentsOnAppear, true)
            .environment(\.isGallerySnapshot, true)
            // Our own animations land at once, so a picture never catches a placeholder printing
            // in or rows rising in partway; iOS's own motion is the transaction's, which is off.
            .motionPolicy(speed: 0, reduced: false)
            .environment(\.dynamicTypeSize, environment.textSize)
            .environment(\.workspaceLayout, environment.ipad ? .expanded : .compact)
            .galleryLook(environment.thingforge ? .app : GalleryLook(theme: .system, complexion: .ember))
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

    /// A whole-screen entry gets the device's window; anything else its stage: the window's
    /// width (a form or list fills it edge to edge on iPhone, as on the stage), as tall as it
    /// wants to be, at least its minimum, unless it takes all the height it's offered (a list
    /// or form), when it gets a little more than its minimum.
    private static func size(of view: some View, for entry: GalleryEntry, in environment: SnapshotEnvironment) -> CGSize {
        guard let minimum = entry.stage.minHeight else {
            return environment.ipad ? Snapshot.Layout.expanded.size : Snapshot.Layout.compact.size
        }
        let width = environment.ipad ? Snapshot.Layout.medium.size.width : Snapshot.Layout.compact.size.width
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
    /// every other variant and state once. `GALLERY_SNAPSHOTS` (entry ids, comma-separated; set
    /// it for a run as `TEST_RUNNER_GALLERY_SNAPSHOTS`) keeps only those entries, in matrix order.
    static var all: [SnapshotCase] {
        let only = ProcessInfo.processInfo.environment["GALLERY_SNAPSHOTS"].map { Set($0.split(separator: ",").map(String.init)) }
        return Registry.snapshotted.filter { only?.contains($0.id) ?? true }.flatMap { entry -> [SnapshotCase] in
            let runs = { (variant: Variant) in
                SnapshotEnvironment.lean.filter {
                    let platform: Platform = $0.ipad ? .iPad : .iPhone
                    return entry.platforms.contains(platform) && variant.platforms.contains(platform)
                }
            }
            let platforms = runs(entry.defaultVariant)
            let main = platforms.map {
                SnapshotCase(entry: entry.id, variant: entry.defaultVariant.id, state: entry.defaultState, environment: $0)
            }
            let first = platforms.first ?? .iPadLight
            let variants = entry.variants.dropFirst().filter(\.snapshotted).map {
                SnapshotCase(entry: entry.id, variant: $0.id, state: entry.defaultState, environment: runs($0).first ?? first)
            }
            let states = entry.states.dropFirst().map {
                SnapshotCase(entry: entry.id, variant: entry.defaultVariant.id, state: $0, environment: first)
            }
            return main + variants + states
        }
    }
}
