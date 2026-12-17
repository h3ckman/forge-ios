// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import TipKit

/// What the Gallery's launch arguments ask for: the page to open on, in which variant, state and
/// backdrop, and a scene at a step. Tune's switches need no flag of ours: they're `UserDefaults`
/// keys, so `-environment.appearance dark` sets one for that launch (the argument domain).
/// `tools/gallery-looks` launches with these to take its pictures (`docs/ui/gallery.md`,
/// *Launch flags*).
struct GalleryLaunch: Equatable {
    /// `-GalleryOpenEntry <id>`: the entry page to open on, with no What's New.
    var entry: String?
    /// `-GalleryVariant <id>`: the entry's variant; its default when unknown.
    var variant: String?
    /// `-GalleryState <state>`: the entry's state, by raw value (`full`, `empty`, `loading`…).
    var state: EntryState?
    /// `-GalleryBackdrop <kind>`: the stage's backdrop (`plain`, `grouped`, `photo`, `darkPhoto`…).
    var backdrop: BackdropKind?
    /// `-GalleryTryIt`: a whole-screen entry runs live at once, as Try It runs it.
    var tryIt = false
    /// `-GalleryOpenScene <id>`: the scene to run full screen from the Scenes tab.
    var scene: String?
    /// `-GallerySceneStep <step>`: where a scene with steps starts (`\.sceneLaunchStep`).
    var sceneStep: String?
    /// `-GalleryHideTips`: closes the Gallery's own tips (Tune's and the entry toolbar's), so
    /// pictures show the page; tips that entries show stay.
    var hidesGalleryTips = false
    /// `-GalleryListEntries <file>`: writes the registry as JSON into the app's Documents
    /// folder and quits.
    var listEntries: String?

    init(arguments: [String]) {
        func value(_ flag: String) -> String? {
            guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else { return nil }
            let value = arguments[index + 1]
            return value.hasPrefix("-") ? nil : value
        }
        entry = value("-GalleryOpenEntry")
        variant = value("-GalleryVariant")
        state = value("-GalleryState").flatMap(EntryState.init(rawValue:))
        backdrop = value("-GalleryBackdrop").flatMap(BackdropKind.init(rawValue:))
        tryIt = arguments.contains("-GalleryTryIt")
        scene = value("-GalleryOpenScene")
        sceneStep = value("-GallerySceneStep")
        hidesGalleryTips = arguments.contains("-GalleryHideTips")
        listEntries = value("-GalleryListEntries")
    }

    static let current = GalleryLaunch(arguments: ProcessInfo.processInfo.arguments)

    /// How the entry page opens: its variant, state, backdrop and Try It.
    var entryOpening: EntryOpening {
        EntryOpening(variant: variant, state: state, backdrop: backdrop, tryIt: tryIt)
    }

    /// Closes the Gallery's own tips for good on this device; Settings › Developer › Reset Tips
    /// brings them back.
    @MainActor func closeGalleryTips() {
        guard hidesGalleryTips else { return }
        EnvironmentTip().invalidate(reason: .tipClosed)
        EntryToolbarTip().invalidate(reason: .tipClosed)
    }
}

/// How an entry page opens: from launch flags, or the defaults.
struct EntryOpening: Hashable {
    var variant: String?
    var state: EntryState?
    var backdrop: BackdropKind?
    var tryIt = false
}

extension EnvironmentValues {
    /// The step a scene opened from `-GallerySceneStep` starts at; nil starts at its first.
    @Entry var sceneLaunchStep: String? = nil
}

/// The registry as `-GalleryListEntries` writes it, for `tools/gallery-looks`.
struct RegistryListing: Encodable {
    struct Entry: Encodable {
        let id: String
        let name: String
        let group: String
        let layer: String
        let stage: String
        let backdrop: String
        let platforms: [String]
        let branchesAtRegularWidth: Bool
        let variants: [Variant]
        let states: [String]
    }

    struct Variant: Encodable {
        let id: String
        let name: String
        let platforms: [String]
    }

    let entries: [Entry]
    let backdrops: [String]

    @MainActor init(_ entries: [GalleryEntry] = Registry.all) {
        func platforms(_ set: Set<Platform>) -> [String] { Platform.allCases.filter(set.contains).map(\.rawValue) }
        self.entries = entries.map { entry in
            let stage = switch entry.stage {
            case .inline: "inline"
            case .fill: "fill"
            case .screen: "screen"
            }
            return Entry(id: entry.id, name: String(localized: entry.name), group: entry.group.rawValue,
                         layer: entry.layer.rawValue, stage: stage, backdrop: entry.backdrop.rawValue,
                         platforms: platforms(entry.platforms), branchesAtRegularWidth: entry.branchesAtRegularWidth,
                         variants: entry.variants.map {
                             Variant(id: $0.id, name: String(localized: $0.name), platforms: platforms($0.platforms))
                         },
                         states: entry.states.map(\.rawValue))
        }
        backdrops = BackdropKind.allCases.map(\.rawValue)
    }

    /// Writes the listing to `name` in the app's Documents folder.
    func write(named name: String) throws {
        let folder = URL.documentsDirectory
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        // A file name only, so the listing stays inside Documents.
        let file = folder.appending(path: URL(filePath: name).lastPathComponent)
        try encoder.encode(self).write(to: file, options: .atomic)
    }
}
