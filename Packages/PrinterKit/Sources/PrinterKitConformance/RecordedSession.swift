// SPDX-License-Identifier: MPL-2.0
import Foundation
import PrinterKit

/// A connector's recorded session (plain JSON, D-29): what the host answers, what it
/// pushes, and what the neutral model should make of it. The replay server plays the
/// host's side; `PrinterConformance` checks the connector against `expect`.
///
/// ```json
/// {
///   "connector": "moonraker",
///   "source": "Moonraker API docs (v0.9.x), 2026-12-10",
///   "socket": {
///     "rpc": { "server.info": { "result": { … } }, "printer.info": { "error": { "code": 503, "message": "…" } } },
///     "on": [ { "when": { "method": "printer.objects.subscribe" }, "push": [ { … }, { … } ] } ]
///   },
///   "http": [ { "method": "POST", "path": "/server/files/upload", "status": 201, "body": { … } } ],
///   "expect": {
///     "identity": { "connector": "moonraker", "host": "Moonraker v0.9.3" },
///     "capabilities": ["fileUploading", …],
///     "snapshot": { "firmware": "ready", "job": { "state": "printing", "file": "cube.gcode" }, "progress": 0.25,
///                   "heaters": [ { "id": "extruder", "role": "nozzle0", "actual": 210.4, "target": 210 } ] },
///     "upload": { "path": "conformance.gcode" },
///     "refuses": ["pause", "resume", "cancel"]
///   }
/// }
/// ```
///
/// - `socket.rpc`: JSON-RPC replies by method; the reply echoes the request's id. A
///   method that isn't listed gets `"ok"`. `{"silent": true}` never answers.
/// - `socket.on`: frames pushed after a client frame matching `when` (a partial
///   match: every key given must match; `"*"` matches any value).
/// - `http`: routes by method and path (a trailing `*` matches a prefix; a `?query`
///   in the route must match too). Anything else gets a 404.
/// - `expect.refuses` (optional): the job commands (`pause`, `resume`, `cancel`) the host
///   turns down in this state; the connector must throw `PrinterError.notAllowed`.
///
/// `SessionRecorder` writes these from a real host.
public struct RecordedSession: Sendable {
    public var name: String
    public var connector: ConnectorID
    public var source: String?
    public var rpc: [String: JSONValue]
    public var pushRules: [(when: JSONValue, push: [JSONValue])]
    public var routes: [Route]
    public var expect: JSONValue
    /// Whether the connector talks over a socket (reconnect is checked only then).
    public var hasSocket: Bool

    public struct Route: Sendable {
        public var method: String
        public var path: String
        public var status: Int
        public var body: JSONValue?
        public var headers: [String: String]
    }

    public init(contentsOf url: URL) throws {
        try self.init(json: JSONValue(parsing: Data(contentsOf: url)), name: url.deletingPathExtension().lastPathComponent)
    }

    public init(json: JSONValue, name: String) throws {
        guard let connector = json["connector"]?.stringValue else {
            throw PrinterError.decoding("A recorded session needs a connector")
        }
        self.name = name
        self.connector = ConnectorID(connector)
        source = json["source"]?.stringValue
        rpc = json["socket"]?["rpc"]?.objectValue ?? [:]
        pushRules = (json["socket"]?["on"]?.arrayValue ?? []).compactMap { rule in
            guard let when = rule["when"] else { return nil }
            return (when, rule["push"]?.arrayValue ?? [])
        }
        routes = (json["http"]?.arrayValue ?? []).compactMap { route in
            guard let method = route["method"]?.stringValue, let path = route["path"]?.stringValue else { return nil }
            return Route(
                method: method.uppercased(), path: path, status: route["status"]?.intValue ?? 200, body: route["body"],
                headers: (route["headers"]?.objectValue ?? [:]).compactMapValues(\.stringValue)
            )
        }
        expect = json["expect"] ?? [:]
        hasSocket = json["socket"] != nil
    }
}

/// Partial JSON matching for `when` rules and expectations.
enum JSONMatch {
    static func matches(_ pattern: JSONValue, _ value: JSONValue?) -> Bool {
        if pattern == "*" { return value != nil && value != .null }
        guard let value else { return false }
        if let object = pattern.objectValue {
            return object.allSatisfy { key, sub in matches(sub, value[key]) }
        }
        if case .number(let expected) = pattern, case .number(let actual) = value {
            return abs(expected - actual) < 0.0005
        }
        return pattern == value
    }
}
