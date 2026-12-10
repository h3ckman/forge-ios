// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A file on the printer, its host, or in an export folder.
public struct RemoteFile: Sendable, Equatable {
    /// Relative to the location: `"subdir/part.gcode"`. Pass it to `startPrint` and `deleteFile`.
    public var path: String
    /// Where on the host it is, in the host's words (Moonraker's root, OctoPrint's
    /// origin `"local"` or `"sdcard"`), if the host has more than one place.
    public var location: String?
    public var modified: Date?
    public var size: Int?

    public init(path: String, location: String? = nil, modified: Date? = nil, size: Int? = nil) {
        self.path = path
        self.location = location
        self.modified = modified
        self.size = size
    }

    /// The last path component.
    public var name: String { path.split(separator: "/").last.map(String.init) ?? path }
}

/// Options for an upload.
public struct UploadOptions: Sendable, Equatable {
    /// A folder under the connector's upload location, created if missing.
    public var folder: String?
    /// Start printing once the upload lands, where the connector can (`JobControlling`).
    /// Callers must have run the preflight checklist first (D-17).
    public var startPrint: Bool
    /// Send a SHA-256 checksum so the host verifies the bytes, where it can.
    public var verifyChecksum: Bool

    public init(folder: String? = nil, startPrint: Bool = false, verifyChecksum: Bool = true) {
        self.folder = folder
        self.startPrint = startPrint
        self.verifyChecksum = verifyChecksum
    }
}

/// What an upload did.
public struct UploadResult: Sendable, Equatable {
    public var file: RemoteFile
    public var printStarted: Bool
    /// The host queued the job instead of starting it (Moonraker's job queue).
    public var printQueued: Bool
    /// The checksum PrinterKit sent, if any.
    public var checksum: String?

    public init(file: RemoteFile, printStarted: Bool = false, printQueued: Bool = false, checksum: String? = nil) {
        self.file = file
        self.printStarted = printStarted
        self.printQueued = printQueued
        self.checksum = checksum
    }
}

/// A camera.
public struct Webcam: Sendable, Equatable {
    public var name: String
    /// An MJPEG (or other) stream, resolved against the host.
    public var streamURL: URL?
    /// A still image, resolved against the host.
    public var snapshotURL: URL?
    public var isEnabled: Bool
    public var flipHorizontal: Bool
    public var flipVertical: Bool
    /// Clockwise degrees: 0, 90, 180, 270.
    public var rotation: Int
    /// `"W:H"`, e.g. `"4:3"`, where known.
    public var aspectRatio: String?
    public var targetFPS: Int?
    /// The host's name for the streaming service (`"mjpegstreamer-adaptive"`, `"webrtc-camerastreamer"`…).
    public var service: String?

    public init(
        name: String, streamURL: URL? = nil, snapshotURL: URL? = nil, isEnabled: Bool = true,
        flipHorizontal: Bool = false, flipVertical: Bool = false, rotation: Int = 0,
        aspectRatio: String? = nil, targetFPS: Int? = nil, service: String? = nil
    ) {
        self.name = name
        self.streamURL = streamURL
        self.snapshotURL = snapshotURL
        self.isEnabled = isEnabled
        self.flipHorizontal = flipHorizontal
        self.flipVertical = flipVertical
        self.rotation = rotation
        self.aspectRatio = aspectRatio
        self.targetFPS = targetFPS
        self.service = service
    }

    /// Resolves a stream or snapshot URL against the host (they're often relative).
    public static func resolve(_ string: String?, against base: URL) -> URL? {
        guard let string, !string.isEmpty else { return nil }
        if let absolute = URL(string: string), absolute.scheme != nil { return absolute }
        // Relative paths are relative to the host's root, not to a path prefix.
        return URL(string: string, relativeTo: base)?.absoluteURL
    }
}
