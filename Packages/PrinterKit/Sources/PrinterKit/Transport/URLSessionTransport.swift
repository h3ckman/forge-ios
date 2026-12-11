// SPDX-License-Identifier: MPL-2.0
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// `Transport` over `URLSessionWebSocketTask`.
///
/// Uses the completion-handler APIs, which exist on Apple platforms and in
/// swift-corelibs-foundation alike.
public struct URLSessionWebSocketTransport: Transport {
    private let session: URLSession
    /// Largest frame accepted; Klipper's object lists and file lists can be big.
    private let maximumMessageSize: Int

    public init(session: URLSession = .shared, maximumMessageSize: Int = 16 * 1024 * 1024) {
        self.session = session
        self.maximumMessageSize = maximumMessageSize
    }

    public func connect(_ request: TransportRequest) async throws -> any TransportConnection {
        var urlRequest = URLRequest(url: request.url)
        for (name, value) in request.headers {
            urlRequest.setValue(value, forHTTPHeaderField: name)
        }
        let task = session.webSocketTask(with: urlRequest)
        task.maximumMessageSize = maximumMessageSize
        task.resume()
        let connection = WebSocketConnection(task: task)
        // URLSession opens lazily; a ping proves the handshake finished, so a
        // wrong host or a refused upgrade fails here rather than on first use.
        try await connection.ping()
        return connection
    }
}

/// Wraps a task; `URLSessionWebSocketTask` is thread-safe but not declared
/// `Sendable` everywhere, hence the unchecked conformance.
final class WebSocketConnection: TransportConnection, @unchecked Sendable {
    private let task: URLSessionWebSocketTask

    init(task: URLSessionWebSocketTask) {
        self.task = task
    }

    func ping() async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            task.sendPing { error in
                if let error {
                    continuation.resume(throwing: PrinterError.transport(error.localizedDescription))
                } else {
                    continuation.resume()
                }
            }
        }
    }

    func send(_ text: String) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            task.send(.string(text)) { error in
                if let error {
                    continuation.resume(throwing: PrinterError.transport(error.localizedDescription))
                } else {
                    continuation.resume()
                }
            }
        }
    }

    func receive() async throws -> String {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<String, any Error>) in
            task.receive { result in
                switch result {
                case .success(.string(let text)):
                    continuation.resume(returning: text)
                case .success(.data(let data)):
                    continuation.resume(returning: String(decoding: data, as: UTF8.self))
                case .success:
                    continuation.resume(returning: "")
                case .failure(let error):
                    continuation.resume(throwing: PrinterError.transport(error.localizedDescription))
                }
            }
        }
    }

    func close() async {
        task.cancel(with: .normalClosure, reason: nil)
    }
}

/// `HTTPClient` over `URLSession`.
public struct URLSessionHTTPClient: HTTPClient {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method
        for (name, value) in request.headers {
            urlRequest.setValue(value, forHTTPHeaderField: name)
        }
        let body = request.body
        return try await withCheckedThrowingContinuation { continuation in
            let completion: @Sendable (Data?, URLResponse?, (any Error)?) -> Void = { data, response, error in
                if let error {
                    continuation.resume(throwing: PrinterError.transport(error.localizedDescription))
                    return
                }
                guard let http = response as? HTTPURLResponse else {
                    continuation.resume(throwing: PrinterError.transport("No HTTP response"))
                    return
                }
                var headers: [String: String] = [:]
                for (key, value) in http.allHeaderFields {
                    headers[String(describing: key)] = String(describing: value)
                }
                continuation.resume(returning: HTTPResponse(status: http.statusCode, headers: headers, body: data ?? Data()))
            }
            // GET and DELETE go without a body; an upload task would add one.
            let task = body.isEmpty
                ? session.dataTask(with: urlRequest, completionHandler: completion)
                : session.uploadTask(with: urlRequest, from: body, completionHandler: completion)
            task.resume()
        }
    }
}
