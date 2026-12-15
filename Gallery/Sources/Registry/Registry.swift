// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The one list (forge D-63). Every entry is declared once, in its group's file under
/// `Entries/`, and gathered here; nothing else lists entries. Browse, Search, the entry pages,
/// the snapshot matrix and the accessibility identifiers are all generated from `all`.
enum Registry {
    static let all: [GalleryEntry] = NavigationEntries.all
        + ListsAndRowsEntries.all
        + CollectionsAndCardsEntries.all
        + StatusAndDataEntries.all
        + ChartCompositeEntries.all
        + FormsAndInputEntries.all
        + MenusAndPickersEntries.all
        + PresentationsEntries.all
        + FeedbackAndTeachingEntries.all
        + GlassAndOverlaysEntries.all
        + EffectsEntries.all
        + MediaAndCaptureEntries.all
        + GlanceEntries.all
        + KitEntries.all
        + FlowPatternEntries.all
        + RowsAndStatusPatternEntries.all
        + CollectionPatternEntries.all
        + GlassMediaPatternEntries.all
        + IdentityPatternEntries.all
        + SymbolEntries.all
        + RevealEntries.all
        + CaptureEntries.all
        + SceneKitPrinterEntries.all
        + SceneKitCreateEntries.all
        + SceneEntries.all

    private static let byID: [String: GalleryEntry] = Dictionary(all.map { ($0.id, $0) }) { first, _ in first }

    static func entry(_ id: String) -> GalleryEntry? { byID[id] }

    static func entries(in group: EntryGroup) -> [GalleryEntry] { all.filter { $0.group == group } }

    /// The entries that cite rule `number`.
    static func entries(following number: Int) -> [GalleryEntry] { all.filter { $0.rules.contains(number) } }

    /// Every entry the snapshot matrix draws: each native and kit entry, every variant and state.
    static var snapshotted: [GalleryEntry] { all.filter { $0.layer != .scene } }
}

/// Accessibility identifiers, all from entry ids, so UI tests never need retrofitting.
enum GalleryID {
    static func card(_ entry: String) -> String { "card.\(entry)" }
    static func stage(_ entry: String) -> String { "stage.\(entry)" }
    static func variant(_ entry: String, _ variant: String) -> String { "variant.\(entry).\(variant)" }
    static func state(_ entry: String, _ state: EntryState) -> String { "state.\(entry).\(state.rawValue)" }
    static func variantNote(_ entry: String) -> String { "variant-note.\(entry)" }
    static func control(_ entry: String, _ control: String) -> String { "control.\(entry).\(control)" }
    static func rule(_ number: Int) -> String { "rule.\(number)" }
    static let environmentBar = "environment-bar"
}
