// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Who is connecting, sent with `server.connection.identify`.
public struct ClientInfo: Sendable, Equatable {
    public enum Kind: String, Sendable {
        case web, mobile, desktop, display, bot, agent, other
    }

    public var name: String
    public var version: String
    public var kind: Kind
    public var url: String

    public init(name: String, version: String, kind: Kind = .mobile, url: String) {
        self.name = name
        self.version = version
        self.kind = kind
        self.url = url
    }
}

/// `server.info`: Moonraker itself and its link to Klipper.
public struct ServerInfo: Sendable, Equatable {
    public var klippyConnected: Bool?
    public var klippyState: KlippyState?
    public var components: [String]
    public var failedComponents: [String]
    public var registeredDirectories: [String]
    public var warnings: [String]
    public var websocketCount: Int?
    public var moonrakerVersion: String?
    /// `[major, minor, patch]`.
    public var apiVersion: [Int]
    public var apiVersionString: String?

    public init(_ json: JSONValue) {
        klippyConnected = json["klippy_connected"]?.boolValue
        klippyState = json["klippy_state"]?.stringValue.map(KlippyState.init(rawValue:))
        components = json["components"]?.arrayValue?.compactMap(\.stringValue) ?? []
        failedComponents = json["failed_components"]?.arrayValue?.compactMap(\.stringValue) ?? []
        registeredDirectories = json["registered_directories"]?.arrayValue?.compactMap(\.stringValue) ?? []
        warnings = json["warnings"]?.arrayValue?.compactMap(\.stringValue) ?? []
        websocketCount = json["websocket_count"]?.intValue
        moonrakerVersion = json["moonraker_version"]?.stringValue
        apiVersion = json["api_version"]?.arrayValue?.compactMap(\.intValue) ?? []
        apiVersionString = json["api_version_string"]?.stringValue
    }
}

/// `printer.info`: Klipper's host process.
public struct PrinterInfo: Sendable, Equatable {
    public var state: KlippyState?
    public var stateMessage: String?
    public var hostname: String?
    public var softwareVersion: String?
    public var cpuInfo: String?
    public var configFile: String?
    public var logFile: String?

    public init(_ json: JSONValue) {
        state = json["state"]?.stringValue.map(KlippyState.init(rawValue:))
        stateMessage = json["state_message"]?.stringValue
        hostname = json["hostname"]?.stringValue
        softwareVersion = json["software_version"]?.stringValue
        cpuInfo = json["cpu_info"]?.stringValue
        // The docs' table says `configfile`, their example `config_file`; take either.
        configFile = (json["config_file"] ?? json["configfile"])?.stringValue
        logFile = json["log_file"]?.stringValue
    }
}

/// A file in one of Moonraker's roots (`server.files.list`, uploads).
public struct RemoteFile: Sendable, Equatable {
    /// Relative to `root`: `"subdir/part.gcode"`.
    public var path: String
    public var root: String?
    public var modified: Date?
    public var size: Int?
    /// `"rw"`, `"r"`, or `""`.
    public var permissions: String?

    public init(path: String, root: String? = nil, modified: Date? = nil, size: Int? = nil, permissions: String? = nil) {
        self.path = path
        self.root = root
        self.modified = modified
        self.size = size
        self.permissions = permissions
    }

    init?(_ json: JSONValue) {
        // Older Moonraker versions called it `filename`; accept both.
        guard let path = (json["path"] ?? json["filename"])?.stringValue else { return nil }
        self.init(
            path: path,
            root: json["root"]?.stringValue,
            modified: json["modified"]?.doubleValue.map(Date.init(timeIntervalSince1970:)),
            size: json["size"]?.intValue,
            permissions: json["permissions"]?.stringValue
        )
    }
}

/// A camera from `server.webcams.list`.
public struct Webcam: Sendable, Equatable {
    public var name: String
    public var uid: String?
    public var location: String?
    public var service: String?
    public var enabled: Bool?
    public var icon: String?
    public var targetFPS: Int?
    public var targetFPSIdle: Int?
    /// As configured: often a path (`/webcam/?action=stream`) relative to the host.
    public var streamURL: String?
    /// Empty when the service has no snapshots.
    public var snapshotURL: String?
    public var flipHorizontal: Bool?
    public var flipVertical: Bool?
    /// Clockwise degrees: 0, 90, 180, 270.
    public var rotation: Int?
    /// `"W:H"`, e.g. `"4:3"`.
    public var aspectRatio: String?
    /// `"config"` (from moonraker.conf, read-only) or `"database"`.
    public var source: String?
    public var extraData: JSONValue?

    init?(_ json: JSONValue) {
        guard let name = json["name"]?.stringValue else { return nil }
        self.name = name
        uid = json["uid"]?.stringValue
        location = json["location"]?.stringValue
        service = json["service"]?.stringValue
        enabled = json["enabled"]?.boolValue
        icon = json["icon"]?.stringValue
        targetFPS = json["target_fps"]?.intValue
        targetFPSIdle = json["target_fps_idle"]?.intValue
        streamURL = json["stream_url"]?.stringValue
        snapshotURL = json["snapshot_url"]?.stringValue
        flipHorizontal = json["flip_horizontal"]?.boolValue
        flipVertical = json["flip_vertical"]?.boolValue
        rotation = json["rotation"]?.intValue
        aspectRatio = json["aspect_ratio"]?.stringValue
        source = json["source"]?.stringValue
        extraData = json["extra_data"]
    }

    /// Resolves a stream or snapshot URL against the host (they're often relative).
    public static func resolve(_ string: String?, against base: URL) -> URL? {
        guard let string, !string.isEmpty else { return nil }
        if let absolute = URL(string: string), absolute.scheme != nil { return absolute }
        return URL(string: string, relativeTo: base)?.absoluteURL
    }
}

/// Options for an upload.
public struct UploadOptions: Sendable, Equatable {
    /// `"gcodes"` (default) or `"config"`.
    public var root: String
    /// A subfolder under the root, created if missing.
    public var path: String?
    /// Start printing once the upload lands. Only for the `gcodes` root. Callers
    /// must have run the preflight checklist first (D-17).
    public var startPrint: Bool
    /// Send a SHA-256 checksum so Moonraker verifies the bytes (where available).
    public var sendChecksum: Bool

    public init(root: String = "gcodes", path: String? = nil, startPrint: Bool = false, sendChecksum: Bool = true) {
        self.root = root
        self.path = path
        self.startPrint = startPrint
        self.sendChecksum = sendChecksum
    }
}

/// Moonraker's answer to an upload.
public struct UploadResult: Sendable, Equatable {
    public var item: RemoteFile
    public var printStarted: Bool
    public var printQueued: Bool
    public var action: String?
    /// The checksum PrinterKit sent, if any.
    public var checksum: String?

    init(_ json: JSONValue, checksum: String?) throws {
        // HTTP replies may be wrapped in `{"result": …}`; accept either form.
        let body = json["result"]?.objectValue != nil ? json["result"]! : json
        guard let itemJSON = body["item"], let item = RemoteFile(itemJSON) else {
            throw PrinterError.decoding("Upload reply has no item")
        }
        self.item = item
        printStarted = body["print_started"]?.boolValue ?? false
        printQueued = body["print_queued"]?.boolValue ?? false
        action = body["action"]?.stringValue
        self.checksum = checksum
    }
}
