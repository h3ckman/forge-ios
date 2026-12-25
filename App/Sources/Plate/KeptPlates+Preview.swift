// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

extension KeptPlates {
    /// A store in a temporary folder with two kept plates, from five minutes ago and a day ago (previews).
    static func preview(now: Date = .now) -> KeptPlates {
        let folder = URL.temporaryDirectory.appending(path: "KeptPlatesPreview-\(UUID().uuidString)")
        for (title, minutes, count) in [("Plate", 5.0, 2), ("Bracket test", 24 * 60.0, 1)] {
            let record = KeptPlate(id: UUID(), title: title, kept: now.addingTimeInterval(-minutes * 60), objectCount: count,
                                   machine: .ender3Pro, settings: CommonSettings(), objects: [])
            let dir = folder.appending(path: record.id.uuidString)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? encoder.encode(record).write(to: dir.appending(path: recordFile))
        }
        return KeptPlates(folder: folder)
    }
}
