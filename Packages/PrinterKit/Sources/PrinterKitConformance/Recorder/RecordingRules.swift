// SPDX-License-Identifier: MPL-2.0
import Foundation
import PrinterKit

/// What a connector may send while it's recorded, and what a recording keeps of the
/// answers: the fields the connector reads, plus plain numbers beside them. A connector
/// that learns to read a new field adds it here.
struct RecordingRules: Sendable {
    struct Route: Sendable {
        var method: String
        /// A trailing `*` stands for a file's path.
        var path: String
        var query: String?
        /// Whether sending it changes nothing on the printer or its host.
        var isRead: Bool
        /// `nil` for answers without a body.
        var reply: FieldRule?
        /// The only body a read may carry.
        var body: JSONValue?
    }

    var routes: [Route] = []
    /// JSON-RPC methods, all of them reads, with the rule for each `result`.
    var calls: [String: FieldRule] = [:]
    /// Socket frames that aren't JSON-RPC, by their one key.
    var frames: Set<String> = []
    /// The rule for each message the host pushes, whole; `nil` drops it.
    var push: @Sendable (JSONValue) -> FieldRule?
    /// The rule for the body of an HTTP error.
    var error: FieldRule = .object(["error": .message])

    static func rules(for connector: ConnectorID) throws -> RecordingRules {
        switch connector {
        case .octoPrint: octoPrint
        case .moonraker: moonraker
        default: throw PrinterError.unsupported("Recording needs rules for the \(connector) connector")
        }
    }

    // MARK: - OctoPrint

    static let octoPrint = RecordingRules(
        routes: [
            Route(method: "GET", path: "/api/version", isRead: true, reply: .object(["api": .version, "server": .version, "text": .softwareName])),
            Route(method: "GET", path: "/api/connection", isRead: true, reply: .object([
                "current": .object(["state": octoPrintState, "printerProfile": profile]),
                "options": .object(["printerProfiles": .list(.object(["id": profile, "name": .name(.printer)])), "printerProfilePreference": profile]),
            ])),
            // A passive login only tells whose key this is.
            Route(method: "POST", path: "/api/login", isRead: true, reply: .object([
                "name": .name(.user), "session": .name(.session), "active": .flag, "admin": .flag, "user": .flag, "_is_external_client": .flag,
            ]), body: ["passive": true]),
            Route(method: "GET", path: "/api/files/local", query: "recursive=true", isRead: true, reply: .object([
                "files": .list(octoPrintFile), "local": .object(["files": .list(octoPrintFile)]),
            ])),
            Route(method: "GET", path: "/api/settings", isRead: true, reply: .object(["webcam": octoPrintWebcam])),
            Route(method: "POST", path: "/api/files/local", isRead: false, reply: .object([
                "done": .flag, "effectivePrint": .flag, "effectiveSelect": .flag,
                "files": .object(["local": octoPrintUpload]), "file": octoPrintUpload,
            ])),
            Route(method: "POST", path: "/api/files/local/*", isRead: false),
            Route(method: "DELETE", path: "/api/files/local/*", isRead: false),
            Route(method: "POST", path: "/api/job", isRead: false),
            Route(method: "POST", path: "/api/printer/tool", isRead: false),
            Route(method: "POST", path: "/api/printer/bed", isRead: false),
            Route(method: "POST", path: "/api/printer/chamber", isRead: false),
            Route(method: "POST", path: "/api/printer/printhead", isRead: false),
            Route(method: "POST", path: "/api/printer/command", isRead: false),
        ],
        frames: ["subscribe", "auth"],
        push: { message in
            switch message.objectValue?.keys.first {
            case "connected": .object(["connected": .object(["version": .version, "display_version": .version])])
            case "current": .object(["current": octoPrintCurrent])
            case "history": .object(["history": octoPrintCurrent])
            case "event": .object(["event": octoPrintEvent])
            default: nil
            }
        }
    )

    private static let octoPrintState = FieldRule.text { raw, _ in NeutralNames.octoPrintState(raw) }
    /// `_default` is the profile every OctoPrint starts with.
    private static let profile = FieldRule.text { raw, names in raw == "_default" ? raw : names.name(.profile, for: raw) }
    private static let origin = FieldRule.word(["local", "sdcard", "printer"])
    private static let octoPrintUpload = FieldRule.object(["name": .file, "path": .file, "origin": origin])

    /// Printable files and the folders they're in; models are left out, as the connector does.
    private static let octoPrintFile: FieldRule = .variant(key: "type", [
        "machinecode": .object([
            "name": .file, "path": .file, "origin": origin, "size": .number, "date": .number,
            "prints": .object([
                "success": .number, "failure": .number,
                "last": .object(["date": .number, "success": .flag, "printTime": .number]),
            ]),
        ]),
        "folder": .object(["name": .folder, "path": .folder, "origin": origin, "children": .list(.nested { octoPrintFile })]),
    ])

    private static let octoPrintWebcam = FieldRule.object([
        "webcamEnabled": .flag, "flipH": .flag, "flipV": .flag, "rotate90": .flag, "streamRatio": .aspectRatio,
        "streamUrl": .webcamAddress, "stream": .webcamAddress, "snapshotUrl": .webcamAddress, "snapshot": .webcamAddress,
        "webcams": .list(.object([
            "name": cameraName, "displayName": cameraName, "flipH": .flag, "flipV": .flag, "rotate90": .flag, "provider": .word(["classicwebcam"]),
            "compat": .object(["stream": .webcamAddress, "snapshot": .webcamAddress, "streamRatio": .aspectRatio]),
            "extras": .object(["stream": .webcamAddress, "snapshot": .webcamAddress]),
        ])),
    ])
    /// The bundled webcam plugin's own names, or a neutral one.
    private static let cameraName = FieldRule.text { raw, names in
        ["classic", "Classic Webcam"].contains(raw) ? raw : names.name(.camera, for: raw)
    }

    private static let octoPrintCurrent = FieldRule.object([
        "state": .object([
            "text": octoPrintState, "error": .message,
            "flags": .object([
                "operational": .flag, "printing": .flag, "paused": .flag, "pausing": .flag, "resuming": .flag, "finishing": .flag, "cancelling": .flag,
                "sdReady": .flag, "error": .flag, "ready": .flag, "closedOrError": .flag,
            ]),
        ]),
        "job": .object([
            "file": .object(["name": .file, "path": .file, "origin": origin, "size": .number, "date": .number]),
            "estimatedPrintTime": .number, "lastPrintTime": .number,
        ]),
        "progress": .object([
            "completion": .number, "filepos": .number, "printTime": .number, "printTimeLeft": .number,
            "printTimeLeftOrigin": .word(["linear", "analysis", "estimate", "average", "mixed-analysis", "mixed-average"]),
        ]),
        "currentZ": .number,
        // The connector takes the newest reading; `history` brings half an hour of them.
        "temps": .list(.members { key, _ in
            if key == "time" { return (key, .number) }
            return OctoPrintConnection.heaterRole(key) == nil ? nil : (key, .object(["actual": .number, "target": .number]))
        }, last: 1),
        "logs": .list(.consoleLine, last: 5),
        "resends": .object(["count": .number, "transmitted": .number, "ratio": .number]),
    ])

    private static let octoPrintEvent: FieldRule = {
        let file = FieldRule.object(["payload": .object(["name": .file, "path": .file, "storage": origin])])
        let folder = FieldRule.object(["payload": .object(["name": .folder, "path": .folder, "storage": origin])])
        return .variant(key: "type", [
            "FirmwareData": .object(["payload": .object(["name": .softwareName])]),
            "UpdatedFiles": .object(["payload": .object([:])]),
            "PrintStarted": .object(["payload": .object(["path": .file])]),
            "PrintDone": .object(["payload": .object(["path": .file])]),
            "PrintCancelling": .object(["payload": .object(["path": .file, "firmwareError": .message])]),
            "FileAdded": file, "FileRemoved": file, "FolderAdded": folder, "FolderRemoved": folder,
        ])
    }()

    // MARK: - Moonraker

    static let moonraker = RecordingRules(
        calls: [
            "server.connection.identify": .object(["connection_id": .always(1)]),
            "server.info": .object([
                "klippy_connected": .flag, "klippy_state": klippyState, "moonraker_version": .version, "api_version": .numbers,
                // The two the connector's capabilities depend on.
                "components": .list(.word(["webcam", "history"])),
            ]),
            "printer.info": .object(["state": klippyState, "state_message": .message, "hostname": .name(.host), "software_version": .version]),
            "printer.objects.list": .object(["objects": .names(.text { raw, names in names.klipperObject(raw) })]),
            "printer.objects.subscribe": .object(["eventtime": .number, "status": klipperStatus]),
            "server.files.list": .list(moonrakerFile),
            "server.webcams.list": .object(["webcams": .list(.object([
                "name": .name(.camera), "stream_url": .webcamAddress, "snapshot_url": .webcamAddress, "enabled": .flag,
                "flip_horizontal": .flag, "flip_vertical": .flag, "rotation": .number, "target_fps": .number, "aspect_ratio": .aspectRatio,
                "service": .word(["mjpegstreamer", "mjpegstreamer-adaptive", "uv4l-mjpeg", "ipstream", "hlsstream", "webrtc-camerastreamer", "webrtc-go2rtc", "webrtc-mediamtx"]),
            ]))]),
            "server.history.list": .object(["count": .number, "jobs": .list(.object([
                "job_id": .name(.job), "filename": .file, "start_time": .number, "end_time": .number, "print_duration": .number,
                "total_duration": .number, "filament_used": .number,
                "status": .word(["in_progress", "completed", "cancelled", "error", "klippy_shutdown", "klippy_disconnect", "server_exit", "interrupted"]),
            ]))]),
        ],
        push: { message in
            let params: FieldRule?
            switch message["method"]?.stringValue {
            case "notify_status_update": params = .tuple([klipperStatus, .number])
            case "notify_klippy_ready", "notify_klippy_shutdown", "notify_klippy_disconnected": params = nil
            case "notify_gcode_response": params = .list(.consoleLine)
            case "notify_filelist_changed":
                params = .list(.object(["action": .word(["create_file", "delete_file", "modify_file", "move_file", "create_dir", "delete_dir", "move_dir"]), "item": moonrakerFile]))
            default: return nil
            }
            var rules: [String: FieldRule] = [
                "jsonrpc": .word(["2.0"]),
                "method": .word(["notify_status_update", "notify_klippy_ready", "notify_klippy_shutdown", "notify_klippy_disconnected", "notify_gcode_response", "notify_filelist_changed"]),
            ]
            rules["params"] = params
            return .object(rules)
        }
    )

    private static let klippyState = FieldRule.word(["ready", "startup", "shutdown", "error", "disconnected"])
    private static let moonrakerFile = FieldRule.object(["path": .file, "filename": .file, "root": .word(["gcodes"]), "modified": .number, "size": .number])

    private static let klipperStatus = FieldRule.members { object, names in
        guard let name = names.klipperObject(object) else { return nil }
        let fields: [String: FieldRule]
        switch object {
        case "webhooks": fields = ["state": klippyState, "state_message": .message]
        case "print_stats":
            fields = [
                "filename": .file, "total_duration": .number, "print_duration": .number, "filament_used": .number, "message": .message,
                "state": .word(["standby", "printing", "paused", "complete", "error", "cancelled"]),
                "info": .object(["total_layer": .number, "current_layer": .number]),
            ]
        case "virtual_sdcard": fields = ["progress": .number, "is_active": .flag, "file_position": .number, "file_size": .number]
        case "display_status": fields = ["progress": .number, "message": .message]
        case "toolhead":
            fields = [
                "homed_axes": .word(["", "x", "y", "z", "xy", "xz", "yz", "xyz"]), "position": .numbers, "print_time": .number, "estimated_print_time": .number,
                "max_velocity": .number, "max_accel": .number, "axis_minimum": .numbers, "axis_maximum": .numbers,
            ]
        case "gcode_move": fields = ["speed_factor": .number, "extrude_factor": .number, "gcode_position": .numbers, "homing_origin": .numbers]
        case KlipperObjects.excludeObject:
            fields = [
                "objects": .list(.object(["name": .name(.object), "center": .numbers])),
                "excluded_objects": .list(.name(.object)), "current_object": .name(.object),
            ]
        default: fields = ["temperature": .number, "target": .number, "power": .number, "pressure_advance": .number, "speed": .number, "rpm": .number]
        }
        return (name, .object(fields))
    }
}
