// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// What's New in the Gallery: the entries added since it was last opened, as the kit's
/// What's New sheet, each with Open.
struct WhatsNewInGallery: View {
    let entries: [GalleryEntry]
    let open: (GalleryEntry) -> Void
    let done: () -> Void

    var body: some View {
        WhatsNewSheet(
            title: Text("What's New in the Gallery"),
            features: entries.map { entry in
                WhatsNewSheet.Feature(id: entry.id, title: Text(entry.name), detail: Text(entry.summary),
                                      systemImage: entry.group.systemImage, color: entry.group.color) { open(entry) }
            },
            openTitle: Text("Open"),
            continueTitle: Text("Continue"),
            onContinue: done)
        .presentationDetents([.large])
    }

    /// The entries added after `lastOpened` (an ISO date), newest first and at most a handful;
    /// on the first launch, the newest few, to show what's there.
    static func entries(since lastOpened: String?) -> [GalleryEntry] {
        guard let lastOpened else { return latest(since: nil) }
        return latest(since: lastOpened)
    }

    static func latest(since date: String?) -> [GalleryEntry] {
        let added = Registry.all.filter { date == nil || $0.added > date! }
        // One from each group first, so the sheet shows the range rather than six tab bars.
        var seen = Set<EntryGroup>()
        let spread = added.sorted { $0.added > $1.added }.filter { seen.insert($0.group).inserted }
        return Array(spread.prefix(6))
    }
}
