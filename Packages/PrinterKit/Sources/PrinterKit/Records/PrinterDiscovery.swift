// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Finding printers on the local network (forge D-39). The browsing itself is
/// platform code (Bonjour through Apple's Network framework, NSD on Android) behind
/// `PrinterDiscovery`; what the services mean, and how one host's several services become
/// one printer, is here so every platform agrees.
public protocol PrinterDiscovery: Sendable {
    /// The printers found so far, re-sent whenever the list changes, until the stream is dropped.
    func printers() -> AsyncStream<[DiscoveredPrinter]>
    /// The printers found so far and whether the platform lets the app look, re-sent whenever
    /// either changes, until the stream is dropped.
    func updates() -> AsyncStream<DiscoveryUpdate>
}

extension PrinterDiscovery {
    /// For browsers that can't tell whether they may look: their printers, access unknown.
    public func updates() -> AsyncStream<DiscoveryUpdate> {
        AsyncStream { continuation in
            let task = Task {
                for await printers in self.printers() { continuation.yield(DiscoveryUpdate(printers: printers)) }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

/// Whether the platform lets the app browse the local network. On Apple platforms the
/// system asks once (Local Network); until it's answered, and after a no, browsing is
/// blocked and nothing can tell the two apart.
public enum LocalNetworkAccess: Sendable, Hashable {
    case unknown
    case allowed
    case blocked
}

/// One state of a browse: what's been found, and whether browsing is allowed.
public struct DiscoveryUpdate: Sendable, Hashable {
    public var printers: [DiscoveredPrinter]
    public var access: LocalNetworkAccess

    public init(printers: [DiscoveredPrinter] = [], access: LocalNetworkAccess = .unknown) {
        self.printers = printers
        self.access = access
    }
}

/// The DNS-SD services printer hosts announce. Sources, read 2026-12-10:
/// Moonraker `moonraker/components/zeroconf.py` (`_moonraker._tcp`; TXT `route_prefix`,
/// `version`); OctoPrint's bundled discovery plugin (`_octoprint._tcp` and `_http._tcp`;
/// TXT `path`, `version`, `model`); Prusa-Link `prusa/link/service_discovery.py`
/// (`_prusalink._tcp`, plus `_octoprint._tcp` and `_http._tcp` for PrusaSlicer; TXT `path`).
/// `_http._tcp` names no printer, so it isn't browsed.
public enum PrinterService: String, CaseIterable, Sendable, Hashable {
    case moonraker = "_moonraker._tcp"
    case octoPrint = "_octoprint._tcp"
    case prusaLink = "_prusalink._tcp"

    /// The connector that talks to it; `nil` when Forge has none yet (PrusaLink).
    public var connector: ConnectorID? {
        switch self {
        case .moonraker: .moonraker
        case .octoPrint: .octoPrint
        case .prusaLink: nil
        }
    }

    /// The service types to browse (and, on Apple platforms, to list in `NSBonjourServices`).
    public static var bonjourTypes: [String] { allCases.map(\.rawValue) }

    /// When one host announces several services, the most specific one says what it is:
    /// PrusaLink also announces `_octoprint._tcp`, so PrusaLink outranks OctoPrint.
    var rank: Int {
        switch self {
        case .prusaLink: 3
        case .moonraker: 2
        case .octoPrint: 1
        }
    }

    /// The TXT key holding the HTTP path prefix.
    var pathKey: String { self == .moonraker ? "route_prefix" : "path" }
}

/// One resolved service announcement, as the platform browser reports it.
public struct ServiceAnnouncement: Sendable, Hashable {
    /// The DNS-SD instance name: `"Moonraker @ forge-pi"`, `"OctoPrint instance on octopi"`.
    public var name: String
    public var service: PrinterService
    /// An IP address or host name.
    public var host: String
    public var port: Int
    public var txt: [String: String]

    public init(name: String, service: PrinterService, host: String, port: Int, txt: [String: String] = [:]) {
        self.name = name
        self.service = service
        self.host = host
        self.port = port
        self.txt = txt
    }
}

/// A printer host found on the network: one per host and port, whatever it announced.
public struct DiscoveredPrinter: Sendable, Hashable, Identifiable {
    public var id: String { "\(host):\(port)" }
    /// The instance name it announced.
    public var name: String
    /// What it is, from its most specific announcement.
    public var service: PrinterService
    /// An IP address or host name, without an interface scope (`%en0`).
    public var host: String
    public var port: Int
    /// The HTTP path prefix, `""` when it's served at the root.
    public var path: String
    /// The host software's version, if announced.
    public var version: String?

    public init(name: String, service: PrinterService, host: String, port: Int, path: String = "", version: String? = nil) {
        self.name = name
        self.service = service
        self.host = Self.plainHost(host)
        self.port = port
        self.path = path
        self.version = version
    }

    /// The connector to use; `nil` when Forge has none for it yet.
    public var connector: ConnectorID? { service.connector }

    /// The address to save in a printer record, readable by `PrinterEndpoint`.
    public var address: String {
        let hostPart = host.contains(":") && !host.hasPrefix("[") ? "[\(host)]" : host
        return "http://\(hostPart):\(port)\(path)"
    }

    /// A name for a new printer record: the host's name with the service's boilerplate removed.
    public var suggestedName: String {
        var text = name
        for prefix in ["OctoPrint instance on ", "OctoPrint instance ", "PrusaLink at "] where text.hasPrefix(prefix) {
            text.removeFirst(prefix.count)
        }
        if let at = text.range(of: " @ ") { text = String(text[at.upperBound...]) }
        text = text.trimmingCharacters(in: CharacterSet(charactersIn: "\"").union(.whitespaces))
        return text.isEmpty ? host : text
    }

    /// A host without the interface scope a resolver may append (`192.0.2.10%en0`,
    /// `fe80::1%en0`): people shouldn't see it, and URLs can't carry it. IPv4 addresses and
    /// names don't need it; a scoped IPv6 link-local address can't go in a URL either way.
    public static func plainHost(_ host: String) -> String {
        var text = host.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("["), text.hasSuffix("]") { text = String(text.dropFirst().dropLast()) }
        if let percent = text.firstIndex(of: "%") { text = String(text[..<percent]) }
        return text
    }

    /// Merges announcements into printers: one per host and port, typed by the
    /// highest-ranked service it announced, sorted by name.
    public static func merge(_ announcements: [ServiceAnnouncement]) -> [DiscoveredPrinter] {
        var best: [String: ServiceAnnouncement] = [:]
        for announcement in announcements {
            let key = "\(plainHost(announcement.host).lowercased()):\(announcement.port)"
            if let current = best[key], current.service.rank >= announcement.service.rank { continue }
            best[key] = announcement
        }
        return best.values.map { a in
            var path = a.txt[a.service.pathKey] ?? ""
            while path.hasSuffix("/") { path.removeLast() }
            if !path.isEmpty, !path.hasPrefix("/") { path = "/" + path }
            return DiscoveredPrinter(name: a.name, service: a.service, host: a.host, port: a.port, path: path, version: a.txt["version"].flatMap { $0.isEmpty ? nil : $0 })
        }
        .sorted { ($0.suggestedName.localizedLowercase, $0.id) < ($1.suggestedName.localizedLowercase, $1.id) }
    }
}
