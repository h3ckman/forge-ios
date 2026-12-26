// SPDX-License-Identifier: MPL-2.0
#if canImport(Network)
import Foundation
import Network

/// A listener on 127.0.0.1, on a port of the system's choosing, for tests that need a real
/// server on this machine.
final class LocalListener: Sendable {
    let port: UInt16
    private let listener: NWListener

    /// Returns once it listens. `accept` gets each connection, already started, when it's ready.
    init(parameters: NWParameters = .tcp, accept: @escaping @Sendable (NWConnection) -> Void) async throws {
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        let listener = try NWListener(using: parameters)
        // Network's API takes a queue.
        let queue = DispatchQueue(label: "LocalListener")
        listener.newConnectionHandler = { connection in
            connection.stateUpdateHandler = { state in
                if case .ready = state { accept(connection) }
            }
            connection.start(queue: queue)
        }
        port = try await withCheckedThrowingContinuation { continuation in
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
    }

    func stop() { listener.cancel() }
}

/// An HTTP server that gives every request the same answer, and keeps the requests.
actor FixedAnswerHost {
    private(set) var requests: [String] = []
    private var listener: LocalListener?

    /// Starts it; returns its address.
    func start(answering answer: String) async throws -> String {
        let listener = try await LocalListener { connection in
            connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, _, _ in
                let request = String(decoding: data ?? Data(), as: UTF8.self)
                Task {
                    await self.keep(request)
                    connection.send(content: Data(answer.utf8), completion: .contentProcessed { _ in connection.cancel() })
                }
            }
        }
        self.listener = listener
        return "http://127.0.0.1:\(listener.port)"
    }

    private func keep(_ request: String) { requests.append(request) }

    func stop() { listener?.stop() }
}
#endif
