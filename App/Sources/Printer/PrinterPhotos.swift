// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import UIKit

/// The photos people pick for a printer's hero, kept in the app's own Application Support by
/// the printer's id: never in their projects folder (forge D-12), and gone when the printer is.
enum PrinterPhotos {
    static var folder: URL {
        URL.applicationSupportDirectory.appending(path: "Printers", directoryHint: .isDirectory)
    }

    static func url(for id: UUID) -> URL {
        folder.appending(path: "\(id.uuidString).jpg")
    }

    static func image(for id: UUID) -> UIImage? {
        UIImage(contentsOfFile: url(for: id).path(percentEncoded: false))
    }

    /// Saves the photo as a JPEG, at most 2048 points on its long side.
    static func save(_ image: UIImage, for id: UUID) throws {
        let longest = max(image.size.width, image.size.height)
        let scale = longest > 2048 ? 2048 / longest : 1
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        guard let data = resized.jpegData(compressionQuality: 0.85) else { return }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: url(for: id), options: .atomic)
    }

    static func delete(for id: UUID) {
        try? FileManager.default.removeItem(at: url(for: id))
    }
}
