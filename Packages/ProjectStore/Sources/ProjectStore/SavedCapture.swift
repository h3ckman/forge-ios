// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat

/// A capture already saved in a project, as it was read to be continued: where it came from, its
/// record, and what its folder held then. `ProjectWriter.updateProject` saves it back.
public struct SavedCapture: Sendable {
    public let project: URL
    /// The Library folder the project is in, whose security scope reaches it.
    public let location: ProjectLocation
    /// The capture's folder, relative to the project: `captures/2026-12-10T1532`.
    public let folder: String
    public let record: CaptureRecord
    /// Every file and folder that was in the capture's folder, relative to it.
    public let paths: Set<String>
    /// `capture.json` as it was read, so a save can tell whether it has changed since.
    let contents: Data

    /// Why a saved capture can't be continued. Nothing was changed, and nothing was left behind.
    public enum ReadError: Error, Equatable {
        /// The project holds no capture, or is gone.
        case noCapture
        /// `capture.json` isn't a capture this version can make sense of.
        case unreadable
        /// `capture.json` holds more than this version reads, which a save would lose.
        case newerVersion
        /// Some of the capture is in iCloud and not on this device.
        case inCloudOnly
        /// A file the capture names isn't in the project.
        case missingFile(String)
    }

    /// Whether `project` holds a capture, readable or not. Call with the project's scope open.
    public static func exists(in project: URL) -> Bool {
        false
    }

    /// Reads `project`'s newest capture and copies its files into `staging`, laid out as in the
    /// project. The project is only read. Throws rather than give part of a capture.
    public static func newest(in project: URL, at location: ProjectLocation, copyingTo staging: URL) async throws -> SavedCapture {
        throw ReadError.noCapture
    }

    /// Whether `other` is the same capture with the same contents.
    public func isSame(as other: SavedCapture) -> Bool {
        false
    }
}
