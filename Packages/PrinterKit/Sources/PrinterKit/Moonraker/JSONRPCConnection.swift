// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A server-to-client JSON-RPC notification (a message with a method and no id).
public struct JSONRPCNotification: Sendable, Equatable {
    public var method: String
    public var params: JSONValue?

    public init(method: String, params: JSONValue? = nil) {
        self.method = method
        self.params = params
    }
}

/// JSON-RPC 2.0 over one `TransportConnection`: numbered requests, replies
/// matched by id, per-request timeouts, and a stream of notifications.
///
/// It lives for one socket. When the socket closes, every pending request fails
/// with `.connectionClosed` and `notifications` finishes; reconnecting makes a
/// new one (`MoonrakerHost` does that).
actor JSONRPCConnection {
    private let link: any TransportConnection
    private var nextID = 1
    private var pending: [Int: Pending] = [:]
    private var receiveTask: Task<Void, Never>?
    private(set) var isClosed = false

    nonisolated let notifications: AsyncStream<JSONRPCNotification>
    private let notificationSink: AsyncStream<JSONRPCNotification>.Continuation

    private struct Pending {
        let method: String
        let continuation: CheckedContinuation<JSONValue, any Error>
        let timeoutTask: Task<Void, Never>
    }

    init(link: any TransportConnection) {
        self.link = link
        (notifications, notificationSink) = AsyncStream.makeStream(bufferingPolicy: .unbounded)
    }

    /// Starts reading frames. Call once, right after creating the connection.
    func start() {
        guard receiveTask == nil else { return }
        receiveTask = Task { [weak self] in
            guard let self else { return }
            await self.receiveLoop()
        }
    }

    /// Calls `method` and returns its `result`, or throws a `PrinterError`.
    func call(_ method: String, params: JSONValue? = nil, timeout: Duration) async throws -> JSONValue {
        guard !isClosed else { throw PrinterError.notConnected }
        try Task.checkCancellation()

        let id = nextID
        nextID += 1
        var message: [String: JSONValue] = ["jsonrpc": "2.0", "method": .string(method), "id": .number(Double(id))]
        if let params { message["params"] = params }
        let text: String
        do {
            text = String(decoding: try JSONValue.object(message).encoded(), as: UTF8.self)
        } catch {
            throw PrinterError.decoding("Couldn't encode \(method): \(error)")
        }

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                if Task.isCancelled {
                    continuation.resume(throwing: PrinterError.cancelled)
                    return
                }
                let timeoutTask = Task { [weak self] in
                    try? await Task.sleep(for: timeout)
                    guard !Task.isCancelled else { return }
                    await self?.finish(id, with: .failure(PrinterError.timeout(method: method)))
                }
                pending[id] = Pending(method: method, continuation: continuation, timeoutTask: timeoutTask)
                // Registered before sending, so a fast reply always finds its waiter.
                Task { [weak self, link] in
                    do {
                        try await link.send(text)
                    } catch {
                        await self?.finish(id, with: .failure(Self.asPrinterError(error)))
                    }
                }
            }
        } onCancel: {
            Task { [weak self] in await self?.finish(id, with: .failure(PrinterError.cancelled)) }
        }
    }

    /// Closes the socket; pending requests fail with `.connectionClosed`.
    func close() async {
        guard !isClosed else { return }
        receiveTask?.cancel()
        await link.close()
        shutDown()
    }

    // MARK: - Internals

    private func receiveLoop() async {
        while !Task.isCancelled {
            let text: String
            do {
                text = try await link.receive()
            } catch {
                break
            }
            handle(text)
        }
        shutDown()
    }

    private func handle(_ text: String) {
        guard let message = try? JSONValue(parsing: Data(text.utf8)), message.objectValue != nil else { return }

        if let method = message["method"]?.stringValue {
            // Notifications have no id. (Moonraker doesn't send requests to
            // ordinary clients; anything with an id here is ignored.)
            if message["id"] == nil || message["id"] == .null {
                notificationSink.yield(JSONRPCNotification(method: method, params: message["params"]))
            }
            return
        }

        guard let id = message["id"]?.intValue else {
            // Some errors (malformed requests) come back without an id; there's
            // no waiter to give them to.
            return
        }
        if let error = message["error"] {
            let code = error["code"]?.intValue ?? 0
            let text = error["message"]?.stringValue ?? "Unknown error"
            finish(id, with: .failure(PrinterError.fromRPC(code: code, message: text)))
        } else {
            finish(id, with: .success(message["result"] ?? .null))
        }
    }

    private func finish(_ id: Int, with result: Result<JSONValue, any Error>) {
        guard let entry = pending.removeValue(forKey: id) else { return }
        entry.timeoutTask.cancel()
        entry.continuation.resume(with: result)
    }

    private func shutDown() {
        guard !isClosed else { return }
        isClosed = true
        let waiting = pending
        pending.removeAll()
        for entry in waiting.values {
            entry.timeoutTask.cancel()
            entry.continuation.resume(throwing: PrinterError.connectionClosed)
        }
        notificationSink.finish()
    }

    static func asPrinterError(_ error: any Error) -> PrinterError {
        if let error = error as? PrinterError { return error }
        if error is CancellationError { return .cancelled }
        return .transport(String(describing: error))
    }
}
