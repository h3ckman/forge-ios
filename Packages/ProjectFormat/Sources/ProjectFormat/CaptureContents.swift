// SPDX-License-Identifier: MPL-2.0
import Foundation

public extension CaptureRecord {
    /// Whether reading `data` (a `capture.json`) and writing it again would keep all it holds.
    /// `false` for a later format, or a key this version doesn't know at any depth: a file from
    /// a newer version, which must not be written over. Throws when it isn't a capture at all.
    static func keepsAll(of data: Data) throws -> Bool {
        let held = try JSONSerialization.jsonObject(with: data)
        if let format = (held as? [String: Any])?["format"] as? Int, format > currentFormat { return false }
        let record = try JSONDecoder.forge.decode(CaptureRecord.self, from: data)
        let written = try JSONSerialization.jsonObject(with: JSONEncoder.forge.encode(record))
        return keeps(held, in: written, under: nil)
    }

    /// Whether `written` has every key of `held`, but for what is read as something else: the
    /// old `mode` as a goal, and `null` or a depth that isn't `embedded` as their absence.
    private static func keeps(_ held: Any, in written: Any, under parent: String?) -> Bool {
        if let held = held as? [String: Any] {
            guard let written = written as? [String: Any] else { return false }
            return held.allSatisfy { key, value in
                if let kept = written[key] { return keeps(value, in: kept, under: key) }
                return value is NSNull || (key == "mode" && parent == nil)
                    || (key == "embedded" && parent == "depth" && value as? Bool == false)
            }
        }
        if let held = held as? [Any] {
            guard let written = written as? [Any], written.count == held.count else { return false }
            return zip(held, written).allSatisfy { keeps($0, in: $1, under: parent ?? "") }
        }
        return true
    }
}

public extension ProjectLayout {
    /// The folders of a capture's `number`th walk-around, `images` and `checkpoint`, then
    /// `images-2` and `checkpoint-2`: each has its own, so two scans' images never mix.
    static func walkAroundFolders(_ number: Int) -> (images: String, checkpoint: String) {
        let suffix = number > 1 ? "-\(number)" : ""
        return (objectCaptureImagesFolder + suffix, objectCaptureCheckpointFolder + suffix)
    }

    /// The checkpoint folder that goes with a walk-around's `images` folder; `nil` for a folder
    /// `walkAroundFolders(_:)` doesn't name.
    static func checkpointFolder(forImages images: String) -> String? {
        guard images.hasPrefix(objectCaptureImagesFolder) else { return nil }
        let suffix = images.dropFirst(objectCaptureImagesFolder.count)
        guard suffix.isEmpty || (suffix.first == "-" && Int(suffix.dropFirst()) != nil) else { return nil }
        return objectCaptureCheckpointFolder + suffix
    }

    /// `name`, or `model-2.usdz`, `model-3.usdz`, … for `model.usdz`: the first `exists` says is free.
    static func freeFileName(_ name: String, exists: (String) -> Bool) -> String {
        guard exists(name) else { return name }
        let dot = name.lastIndex(of: ".") ?? name.endIndex
        var n = 2
        while exists("\(name[..<dot])-\(n)\(name[dot...])") { n += 1 }
        return "\(name[..<dot])-\(n)\(name[dot...])"
    }
}
