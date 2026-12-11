// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

/// The picture a slicer saved inside a 3MF: the package's thumbnail relationship (3MF Core,
/// OPC), else the files OrcaSlicer, Bambu Studio and PrusaSlicer write by name.
public enum ThreeMFThumbnail {
    /// PNG or JPEG bytes, or `nil` when the package has none.
    public static func embedded(in data: Data) -> Data? {
        guard let zip = try? ZipReader(data) else { return nil }
        var candidates: [String] = []
        if let rels = zip.entry("_rels/.rels"), let xml = try? zip.contents(of: rels) {
            let finder = ThumbnailRelationshipFinder()
            let parser = XMLParser(data: xml)
            parser.delegate = finder
            parser.parse()
            candidates += finder.targets
        }
        candidates += ["Metadata/thumbnail.png", "Metadata/plate_1.png", "Metadata/top_1.png",
                       "Metadata/thumbnail.jpg", "Auxiliaries/.thumbnails/thumbnail_middle.png"]
        for path in candidates {
            guard let entry = zip.entry(path), entry.size > 0, entry.size < 8 * 1024 * 1024,
                  let bytes = try? zip.contents(of: entry), isImage(bytes) else { continue }
            return bytes
        }
        return nil
    }

    /// Reads only as much of the file as the ZIP needs (it's memory-mapped).
    public static func embedded(contentsOf url: URL) -> Data? {
        guard let data = try? Data(contentsOf: url, options: .alwaysMapped) else { return nil }
        return embedded(in: data)
    }

    static func isImage(_ bytes: Data) -> Bool {
        bytes.starts(with: [0x89, 0x50, 0x4E, 0x47]) || bytes.starts(with: [0xFF, 0xD8, 0xFF])
    }
}

private final class ThumbnailRelationshipFinder: NSObject, XMLParserDelegate {
    var targets: [String] = []
    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?,
                attributes: [String: String] = [:]) {
        guard name == "Relationship", let type = attributes["Type"], type.hasSuffix("/thumbnail"),
              let target = attributes["Target"] else { return }
        targets.append(target)
    }
}
