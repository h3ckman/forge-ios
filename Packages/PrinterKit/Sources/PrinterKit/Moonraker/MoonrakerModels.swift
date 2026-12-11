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
struct ServerInfo: Sendable, Equatable {
    var klippyConnected: Bool?
    var klippyState: KlippyState?
    var components: [String]
    var failedComponents: [String]
    var registeredDirectories: [String]
    var warnings: [String]
    var websocketCount: Int?
    var moonrakerVersion: String?
    /// `[major, minor, patch]`.
    var apiVersion: [Int]
    var apiVersionString: String?

    init(_ json: JSONValue) {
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
struct PrinterInfo: Sendable, Equatable {
    var state: KlippyState?
    var stateMessage: String?
    var hostname: String?
    var softwareVersion: String?
    var cpuInfo: String?
    var configFile: String?
    var logFile: String?

    init(_ json: JSONValue) {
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

/// Moonraker's shapes for the neutral file and camera types.
extension RemoteFile {
    /// A file in one of Moonraker's roots (`server.files.list`, uploads).
    init?(moonraker json: JSONValue) {
        // Older Moonraker versions called it `filename`; accept both.
        guard let path = (json["path"] ?? json["filename"])?.stringValue else { return nil }
        self.init(
            path: path,
            location: json["root"]?.stringValue,
            modified: json["modified"]?.doubleValue.map(Date.init(timeIntervalSince1970:)),
            size: json["size"]?.intValue
        )
    }
}

extension Webcam {
    /// A camera from `server.webcams.list`, its URLs resolved against `base`.
    init?(moonraker json: JSONValue, base: URL) {
        guard let name = json["name"]?.stringValue else { return nil }
        self.init(
            name: name,
            streamURL: Webcam.resolve(json["stream_url"]?.stringValue, against: base),
            snapshotURL: Webcam.resolve(json["snapshot_url"]?.stringValue, against: base),
            isEnabled: json["enabled"]?.boolValue ?? true,
            flipHorizontal: json["flip_horizontal"]?.boolValue ?? false,
            flipVertical: json["flip_vertical"]?.boolValue ?? false,
            rotation: json["rotation"]?.intValue ?? 0,
            aspectRatio: json["aspect_ratio"]?.stringValue,
            targetFPS: json["target_fps"]?.intValue,
            service: json["service"]?.stringValue
        )
    }
}

extension UploadResult {
    /// Moonraker's answer to `POST /server/files/upload`.
    init(moonraker json: JSONValue, checksum: String?) throws {
        // HTTP replies may be wrapped in `{"result": …}`; accept either form.
        let body = json["result"]?.objectValue != nil ? json["result"]! : json
        guard let itemJSON = body["item"], let item = RemoteFile(moonraker: itemJSON) else {
            throw PrinterError.decoding("Upload reply has no item")
        }
        self.init(
            file: item,
            printStarted: body["print_started"]?.boolValue ?? false,
            printQueued: body["print_queued"]?.boolValue ?? false,
            checksum: checksum
        )
    }
}

extension JobRecord {
    /// A job from `server.history.list`.
    public init?(moonraker json: JSONValue) {
        guard let id = json["job_id"]?.stringValue, let file = json["filename"]?.stringValue else { return nil }
        let status = json["status"]?.stringValue ?? ""
        let state: JobState = switch status {
        case "completed": .complete
        case "cancelled": .cancelled
        case "error", "klippy_shutdown", "klippy_disconnect", "server_exit", "interrupted": .error
        case "in_progress": .printing
        default: .other(status)
        }
        self.init(
            id: id, file: file, state: state,
            started: json["start_time"]?.doubleValue.map(Date.init(timeIntervalSince1970:)),
            ended: json["end_time"]?.doubleValue.map(Date.init(timeIntervalSince1970:)),
            printingTime: json["print_duration"]?.doubleValue,
            filamentUsed: json["filament_used"]?.doubleValue,
            hostStatus: status.isEmpty ? nil : status
        )
    }
}
