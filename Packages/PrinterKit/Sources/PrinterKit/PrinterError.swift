// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Everything that can go wrong talking to a printer host.
public enum PrinterError: Error, Sendable, Equatable {
    /// The address can't be turned into a printer endpoint.
    case invalidURL(String)
    /// No live connection: `connect()` hasn't succeeded, or it's reconnecting.
    case notConnected
    /// The connection closed while the request was in flight.
    case connectionClosed
    /// No reply within the request timeout.
    case timeout(method: String)
    /// The host answered with an error. Moonraker's JSON-RPC errors mostly use
    /// HTTP-style codes (400, 404, 503…) plus the JSON-RPC ones (-32601 and friends).
    case rpc(code: Int, message: String)
    /// The host refused the credentials (JSON-RPC or HTTP 401/403).
    case unauthorized(String)
    /// An HTTP request failed with this status.
    case http(status: Int, message: String)
    /// The host computed a different SHA-256 for an upload (HTTP 422).
    case checksumMismatch(String)
    /// A reply didn't have the expected shape.
    case decoding(String)
    /// The socket or HTTP layer failed.
    case transport(String)
    /// The connection can't do this (a capability it lacks, starting a print from
    /// an export folder).
    case unsupported(String)
    /// The printer refused because of its state: the nozzle is cold, a job is
    /// running, the firmware isn't ready (HTTP 409 on OctoPrint).
    case notAllowed(String)
    /// The person turned down a request (an OctoPrint AppKeys request).
    case denied(String)
    /// The calling task was cancelled.
    case cancelled
}

extension PrinterError {
    /// Maps a JSON-RPC `error` object to a typed error.
    static func fromRPC(code: Int, message: String) -> PrinterError {
        switch code {
        case 401, 403: return .unauthorized(message)
        default: return .rpc(code: code, message: message)
        }
    }

    /// JSON-RPC "method not found" (-32601), e.g. a component that isn't loaded.
    public var isMethodNotFound: Bool {
        if case .rpc(let code, _) = self { return code == -32601 }
        return false
    }
}

extension PrinterError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .invalidURL(let url): "Not a printer address: \(url)"
        case .notConnected: "Not connected to the printer."
        case .connectionClosed: "The connection to the printer closed."
        case .timeout(let method): "The printer didn't answer \(method) in time."
        case .rpc(let code, let message): "Printer host error \(code): \(message)"
        case .unauthorized(let message): "Not authorized: \(message)"
        case .http(let status, let message): message.isEmpty ? "The host answered HTTP \(status)." : "HTTP \(status): \(message)"
        case .checksumMismatch(let message): "Upload checksum didn't match: \(message)"
        case .decoding(let message): "Unexpected reply: \(message)"
        case .transport(let message): "Connection error: \(message)"
        case .unsupported(let message): "Not supported: \(message)"
        case .notAllowed(let message): "The printer refused: \(message)"
        case .denied(let message): "Denied: \(message)"
        case .cancelled: "Cancelled."
        }
    }
}

extension PrinterError {
    /// Maps a failed HTTP status to a typed error.
    static func fromHTTP(status: Int, message: String) -> PrinterError {
        switch status {
        case 401, 403: .unauthorized(message)
        case 409: .notAllowed(message)
        default: .http(status: status, message: message)
        }
    }
}
