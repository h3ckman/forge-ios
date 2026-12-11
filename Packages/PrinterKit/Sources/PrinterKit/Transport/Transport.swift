// SPDX-License-Identifier: MPL-2.0
import Foundation

/// What to open: a WebSocket URL plus headers for the upgrade request.
public struct TransportRequest: Sendable, Equatable {
    public var url: URL
    public var headers: [String: String]

    public init(url: URL, headers: [String: String] = [:]) {
        self.url = url
        self.headers = headers
    }
}

/// Opens message connections (WebSockets in production, a mock in tests).
/// This is the seam that keeps connectors testable without a printer (the conformance kit replays recorded sessions through it).
public protocol Transport: Sendable {
    func connect(_ request: TransportRequest) async throws -> any TransportConnection
}

/// One open connection carrying text frames.
public protocol TransportConnection: Sendable {
    func send(_ text: String) async throws
    /// The next text frame. Throws once the connection is closed or fails.
    func receive() async throws -> String
    func close() async
}

/// A plain HTTP request; used for uploads and REST hosts (OctoPrint).
public struct HTTPRequest: Sendable, Equatable {
    public var method: String
    public var url: URL
    public var headers: [String: String]
    public var body: Data

    public init(method: String, url: URL, headers: [String: String] = [:], body: Data = Data()) {
        self.method = method
        self.url = url
        self.headers = headers
        self.body = body
    }
}

public struct HTTPResponse: Sendable, Equatable {
    public var status: Int
    public var headers: [String: String]
    public var body: Data

    public init(status: Int, headers: [String: String] = [:], body: Data = Data()) {
        self.status = status
        self.headers = headers
        self.body = body
    }
}

/// Sends HTTP requests; the second seam, so HTTP tests need no network.
public protocol HTTPClient: Sendable {
    func send(_ request: HTTPRequest) async throws -> HTTPResponse
}
