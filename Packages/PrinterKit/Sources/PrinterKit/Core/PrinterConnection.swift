// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A printer, reached through one connector (forge D-39): Moonraker, OctoPrint, a
/// folder to export to… Every connector implements this core and adopts only the
/// capability protocols that are real for it (`FileUploading`, `JobControlling`,
/// `EmergencyStopping`…). Callers ask for a capability, never for a connector type:
///
/// ```swift
/// if await connection.capabilities.contains(.jobControlling),
///    let jobs = connection as? any JobControlling { try await jobs.pausePrint() }
/// ```
///
/// Streams are multicast: each call to `snapshots()` or `events()` returns a new
/// stream, and every stream gets every update until it's dropped.
///
/// Commands that move the printer or start a print are the caller's to guard:
/// remote starts go through the preflight checklist (D-17), and moving the
/// printer is always an explicit action by the person.
public protocol PrinterConnection: Sendable {
    /// Which connector this is, and what it learned about the printer.
    var identity: PrinterIdentity { get async }
    /// What this connection can do right now. A subset of the capability
    /// protocols it adopts: some depend on the printer (a history component that
    /// isn't loaded, a printer without `exclude_object`). Changes arrive as
    /// `.capabilities` events.
    var capabilities: Set<PrinterCapability> { get async }
    var connectionState: ConnectionState { get async }
    var currentSnapshot: PrinterSnapshot { get async }

    /// Opens the connection. Throws if the first attempt fails; after that,
    /// dropped connections are retried by the connector's reconnect policy.
    func connect() async throws
    /// Closes the connection and stops reconnecting.
    func disconnect() async

    /// The printer's state, starting with the current one.
    func snapshots() async -> AsyncStream<PrinterSnapshot>
    /// Connection changes, firmware changes, console lines, file changes.
    func events() async -> AsyncStream<PrinterEvent>
}

/// Which connector a connection belongs to. Open-ended, so a new connector needs
/// no change here.
public struct ConnectorID: RawRepresentable, Hashable, Sendable, Codable, CustomStringConvertible {
    public var rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public init(_ rawValue: String) { self.rawValue = rawValue }
    public var description: String { rawValue }

    /// Tier 0: save or share G-code (Files, an SD-card reader, the share sheet).
    public static let export = ConnectorID("export")
    /// Klipper through Moonraker: stock Klipper printers, or any printer with a Pi.
    public static let moonraker = ConnectorID("moonraker")
    public static let octoPrint = ConnectorID("octoprint")
}

/// What a connector knows about the printer and itself. Fields are `nil` until known.
public struct PrinterIdentity: Sendable, Equatable {
    public var connector: ConnectorID
    /// The printer's model or profile name, as the host reports it.
    public var printerModel: String?
    /// The firmware and its version: `"Klipper v0.12.0"`, `"Marlin 2.1.2"`.
    public var firmware: String?
    /// The host software and its version: `"Moonraker v0.9.3"`, `"OctoPrint 1.11.2"`.
    public var host: String?
    /// The host's network name, if it reports one.
    public var hostname: String?
    /// The printable volume the firmware is configured for, where it reports one.
    public var buildVolume: BuildVolume?

    public init(connector: ConnectorID, printerModel: String? = nil, firmware: String? = nil, host: String? = nil, hostname: String? = nil, buildVolume: BuildVolume? = nil) {
        self.connector = connector
        self.printerModel = printerModel
        self.firmware = firmware
        self.host = host
        self.hostname = hostname
        self.buildVolume = buildVolume
    }
}

/// The link to the printer or its host.
public enum ConnectionState: Sendable, Equatable {
    case disconnected
    case connecting
    case connected
    /// The link dropped; waiting `delay` before attempt `attempt`.
    case reconnecting(attempt: Int, delay: Duration)
    /// Gave up reconnecting after the policy's attempts.
    case failed(PrinterError)
}

/// Things that happen on the printer, besides snapshot changes.
public enum PrinterEvent: Sendable, Equatable {
    case connection(ConnectionState)
    /// The firmware changed state (ready, restarting, halted…).
    case firmware(FirmwareState)
    /// What the connection can do changed (for example once the firmware is ready).
    case capabilities(Set<PrinterCapability>)
    /// The connector learned more about the printer.
    case identity(PrinterIdentity)
    /// A line from the printer's console.
    case console(String)
    /// A file on the printer or its host changed. `action` is the host's word for it
    /// (`"create_file"`, `"delete_file"`, `"added"`, …).
    case filesChanged(action: String, file: RemoteFile?)
    /// Anything else the host sent, passed through: `name` is the host's own
    /// (a Moonraker notification method, an OctoPrint event type).
    case vendor(name: String, payload: JSONValue?)
}

/// Multicast `AsyncStream`s: each subscriber gets every element from the moment it
/// subscribes. Thread-safe, so connectors can yield from anywhere.
final class Broadcast<Element: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuations: [UUID: AsyncStream<Element>.Continuation] = [:]
    private let bufferSize: Int

    init(bufferSize: Int) {
        self.bufferSize = bufferSize
    }

    func subscribe(startingWith initial: Element? = nil) -> AsyncStream<Element> {
        let (stream, continuation) = AsyncStream.makeStream(of: Element.self, bufferingPolicy: .bufferingNewest(bufferSize))
        let id = UUID()
        locked { continuations[id] = continuation }
        continuation.onTermination = { [weak self] _ in
            guard let self else { return }
            self.locked { _ = self.continuations.removeValue(forKey: id) }
        }
        if let initial { continuation.yield(initial) }
        return stream
    }

    func yield(_ element: Element) {
        let current = locked { Array(continuations.values) }
        for continuation in current { continuation.yield(element) }
    }

    func finish() {
        let current = locked {
            defer { continuations.removeAll() }
            return Array(continuations.values)
        }
        for continuation in current { continuation.finish() }
    }

    /// `NSLock.withLock` isn't in every Foundation PrinterKit builds with.
    private func locked<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }
}
