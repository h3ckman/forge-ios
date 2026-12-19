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
    /// `-GalleryControl <id>=<value>`, once per control: the entry's controls as the Controls
    /// panel would set them (a choice's option, `true` or `false`, a count).
    var controls: [String: String] = [:]
    /// `-GalleryOpenScene <id>`: the scene to run full screen from the Scenes tab.
    var scene: String?
    /// `-GallerySceneStep <step>`: where a scene with steps starts (`\.sceneLaunchStep`).
    var sceneStep: String?
    /// `-GalleryHideTips`: hides the Gallery's own tips (Tune's and the entry toolbar's) for that
    /// launch, so pictures show the page; tips that entries show stay.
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
        for (index, argument) in arguments.enumerated() where argument == "-GalleryControl" && arguments.indices.contains(index + 1) {
            let pair = arguments[index + 1].split(separator: "=", maxSplits: 1).map(String.init)
            if pair.count == 2, !pair[0].isEmpty { controls[pair[0]] = pair[1] }
        }
    }

    static let current = GalleryLaunch(arguments: ProcessInfo.processInfo.arguments)

    /// How the entry page opens: its variant, state, backdrop and Try It.
    var entryOpening: EntryOpening {
        EntryOpening(variant: variant, state: state, backdrop: backdrop, tryIt: tryIt, controls: controls)
    }

}

/// What the Gallery's own tips share: whether this launch hides them (`-GalleryHideTips`). A rule
/// rather than invalidating them, so it holds from the first frame, even before TipKit's store has
/// loaded on a fresh install, and only for that launch.
enum GalleryTips {
    @Parameter static var hiddenAtLaunch: Bool = false
}

/// How an entry page opens: from launch flags, or the defaults.
struct EntryOpening: Hashable {
    var variant: String?
    var state: EntryState?
    var backdrop: BackdropKind?
    var tryIt = false
    /// Control values by control id, as `-GalleryControl` gives them.
    var controls: [String: String] = [:]

    /// The values for `controls` that `entry` has, typed by each control's kind; an unknown id, an
    /// option it doesn't offer or a count out of range is left at its default.
    func values(for controls: [EntryControl]) -> ControlValues {
        var values = ControlValues()
        for control in controls {
            guard let raw = self.controls[control.id] else { continue }
            switch control.kind {
            case .toggle:
                if let flag = Bool(raw) { values[control.id] = .flag(flag) }
            case .choice(let options, _):
                if options.contains(raw) { values[control.id] = .choice(raw) }
            case .count(let range, _):
                if let count = Int(raw), range.contains(count) { values[control.id] = .count(count) }
            }
        }
        return values
    }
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
        /// The states this variant shows (`GalleryEntry.states(for:)`).
        let states: [String]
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
                             Variant(id: $0.id, name: String(localized: $0.name), platforms: platforms($0.platforms),
                                     states: entry.states(for: $0).map(\.rawValue))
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
