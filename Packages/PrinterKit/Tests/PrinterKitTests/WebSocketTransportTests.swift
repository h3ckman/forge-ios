// SPDX-License-Identifier: MPL-2.0
#if canImport(Network)
import Foundation
import Network
import Testing
import PrinterKit

/// `URLSessionWebSocketTransport` against a real socket on this machine.
@Suite("WebSocket transport")
struct WebSocketTransportTests {
    /// OctoPrint pushes `connected` as soon as the socket opens. `URLSession` holds back
    /// a ping's answer while a message is unread, so a connect that waits for the answer
    /// before it reads never returns.
    @Test("Connects to a host that speaks first, and keeps what it said")
    func hostSpeaksFirst() async throws {
        let host = try await GreetingHost(greetings: ["one", "two", "three"])
        defer { host.stop() }
        let opened = Opened()
        let opening = Task {
            let connection = try await URLSessionWebSocketTransport().connect(TransportRequest(url: host.url))
            await opened.set(connection)
        }
        defer { opening.cancel() }
        try #require(await eventually(timeout: .seconds(5)) { await opened.connection != nil }, "connect() didn't return")

        let connection = try #require(await opened.connection)
        for greeting in ["one", "two", "three"] { #expect(try await connection.receive() == greeting) }
        try await connection.send("four")
        #expect(try await connection.receive() == "echo four")
        await connection.close()
        await #expect(throws: PrinterError.self) { try await connection.receive() }
    }

    private actor Opened {
        private(set) var connection: (any TransportConnection)?
        func set(_ connection: any TransportConnection) { self.connection = connection }
    }
}

/// A WebSocket server on 127.0.0.1 that greets whoever connects, answers pings and
/// echoes what it's sent.
private final class GreetingHost: Sendable {
    let url: URL
    private let listener: NWListener

    init(greetings: [String]) async throws {
        let webSocket = NWProtocolWebSocket.Options()
        webSocket.autoReplyPing = true
        let parameters = NWParameters.tcp
        parameters.defaultProtocolStack.applicationProtocols.insert(webSocket, at: 0)
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        let listener = try NWListener(using: parameters)
        // Network's API takes a queue.
        let queue = DispatchQueue(label: "GreetingHost")
        listener.newConnectionHandler = { connection in
            connection.stateUpdateHandler = { state in
                guard case .ready = state else { return }
                for greeting in greetings { Self.send(greeting, on: connection) }
                Self.echo(on: connection)
            }
            connection.start(queue: queue)
        }
        let port: UInt16 = try await withCheckedThrowingContinuation { continuation in
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    listener.stateUpdateHandler = nil
                    continuation.resume(returning: listener.port?.rawValue ?? 0)
                case .failed(let error):
                    listener.stateUpdateHandler = nil
                    continuation.resume(throwing: error)
                default: break
                }
            }
            listener.start(queue: queue)
        }
        self.listener = listener
        url = URL(string: "ws://127.0.0.1:\(port)/")!
    }

    func stop() { listener.cancel() }

    private static func send(_ text: String, on connection: NWConnection) {
        let context = NWConnection.ContentContext(identifier: "text", metadata: [NWProtocolWebSocket.Metadata(opcode: .text)])
        connection.send(content: Data(text.utf8), contentContext: context, completion: .idempotent)
    }

    private static func echo(on connection: NWConnection) {
        connection.receiveMessage { data, context, _, error in
            guard error == nil else { return }
            // Pings come through here too.
            let metadata = context?.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata
            if metadata?.opcode == .text, let data { send("echo " + String(decoding: data, as: UTF8.self), on: connection) }
            echo(on: connection)
        }
    }
}
#endif
