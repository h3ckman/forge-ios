// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Any printer host the app can drive (Moonraker today; others only if needed).
///
/// Streams are multicast: each call to `states()` or `events()` returns a new
/// stream, and every stream gets every update until it's dropped.
///
/// Commands that move the printer or start a print (`startPrint`, `upload` with
/// `startPrint`, `runGCode`) are the caller's responsibility to guard: remote
/// starts go through the preflight checklist (D-17).
public protocol PrinterHost: Sendable {
    /// Opens the connection and starts the status subscription. Throws if the
    /// first attempt fails; after that, dropped connections are retried.
    func connect() async throws
    /// Closes the connection and stops reconnecting.
    func disconnect() async

    var connectionState: ConnectionState { get async }
    var currentState: PrinterState { get async }

    /// The merged printer state, starting with the current one.
    func states() async -> AsyncStream<PrinterState>
    /// Connection changes, Klipper lifecycle events, console lines, file changes.
    func events() async -> AsyncStream<PrinterEvent>

    // Reading
    func serverInfo() async throws -> ServerInfo
    func printerInfo() async throws -> PrinterInfo
    func objectNames() async throws -> [String]
    func queryObjects(_ objects: [String: [String]?]) async throws -> [String: JSONValue]
    func files(root: String) async throws -> [RemoteFile]
    func webcams() async throws -> [Webcam]

    // Files
    func upload(_ data: Data, filename: String, options: UploadOptions) async throws -> UploadResult

    // Job control
    func startPrint(filename: String) async throws
    func pausePrint() async throws
    func resumePrint() async throws
    func cancelPrint() async throws
    /// Halts the printer immediately (firmware shutdown). Not a queued `M112`.
    func emergencyStop() async throws

    // G-code
    /// Runs G-code (lines separated by `\n`); returns when Klipper has finished it.
    func runGCode(_ script: String) async throws
}

/// The link to the host.
public enum ConnectionState: Sendable, Equatable {
    case disconnected
    case connecting
    /// Identified; `connectionID` is the host's id for this socket.
    case connected(connectionID: Int?)
    /// The socket dropped; waiting `delay` before attempt `attempt`.
    case reconnecting(attempt: Int, delay: Duration)
    /// Gave up reconnecting after the policy's attempts.
    case failed(PrinterError)
}

/// Things that happen on the host, besides state changes.
public enum PrinterEvent: Sendable, Equatable {
    case connection(ConnectionState)
    /// Klipper finished starting up (and the subscription was renewed).
    case klippyReady
    /// Klipper entered the shutdown state (emergency stop, MCU error…).
    case klippyShutdown
    /// Moonraker lost its link to Klipper.
    case klippyDisconnected
    /// A line from the G-code console (`notify_gcode_response`).
    case gcodeResponse(String)
    /// A file changed in one of Moonraker's roots (`notify_filelist_changed`).
    case fileListChanged(action: String, item: RemoteFile?)
    /// Any other notification, passed through.
    case notification(JSONRPCNotification)
}

extension PrinterHost {
    /// Files in the `gcodes` root.
    public func files() async throws -> [RemoteFile] {
        try await files(root: "gcodes")
    }

    /// Uploads to the `gcodes` root without starting a print.
    public func upload(_ data: Data, filename: String) async throws -> UploadResult {
        try await upload(data, filename: filename, options: UploadOptions())
    }
}
