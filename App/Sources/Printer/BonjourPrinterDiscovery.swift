// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Network
import PrinterKit

/// Bonjour browsing for printer hosts with the Network framework, behind PrinterKit's
/// `PrinterDiscovery`. Browses the types in `PrinterService.bonjourTypes` (also listed in
/// `NSBonjourServices`), resolves each service to an address, and lets PrinterKit merge a
/// host's several announcements into one printer.
struct BonjourPrinterDiscovery: PrinterDiscovery {
    func printers() -> AsyncStream<[DiscoveredPrinter]> {
        AsyncStream { continuation in
            let session = BonjourSession { continuation.yield($0) }
            continuation.onTermination = { _ in session.stop() }
            session.start()
        }
    }
}

/// One browse. All its state is touched only on its own queue.
private final class BonjourSession: @unchecked Sendable {
    private let queue = DispatchQueue(label: "forge.printer.discovery")
    private let onChange: @Sendable ([DiscoveredPrinter]) -> Void
    private var browsers: [NWBrowser] = []
    private var resolving: [String: NWConnection] = [:]
    private var announcements: [String: ServiceAnnouncement] = [:]
    private var stopped = false

    init(onChange: @escaping @Sendable ([DiscoveredPrinter]) -> Void) {
        self.onChange = onChange
    }

    func start() {
        queue.async { [self] in
            for service in PrinterService.allCases {
                let browser = NWBrowser(for: .bonjourWithTXTRecord(type: service.rawValue, domain: nil), using: NWParameters())
                browser.browseResultsChangedHandler = { [weak self] results, _ in
                    self?.update(service, results)
                }
                browser.start(queue: queue)
                browsers.append(browser)
            }
        }
    }

    func stop() {
        queue.async { [self] in
            stopped = true
            browsers.forEach { $0.cancel() }
            browsers = []
            resolving.values.forEach { $0.cancel() }
            resolving = [:]
        }
    }

    private static func key(_ service: PrinterService, _ result: NWBrowser.Result) -> String? {
        guard case .service(let name, _, let domain, _) = result.endpoint else { return nil }
        return "\(service.rawValue)|\(name)|\(domain)"
    }

    private func update(_ service: PrinterService, _ results: Set<NWBrowser.Result>) {
        let current = Dictionary(results.compactMap { r in Self.key(service, r).map { ($0, r) } }, uniquingKeysWith: { a, _ in a })
        let prefix = service.rawValue + "|"
        var changed = false
        for key in announcements.keys where key.hasPrefix(prefix) && current[key] == nil {
            announcements[key] = nil
            changed = true
        }
        for key in resolving.keys where key.hasPrefix(prefix) && current[key] == nil {
            resolving.removeValue(forKey: key)?.cancel()
        }
        for (key, result) in current where announcements[key] == nil && resolving[key] == nil {
            resolve(key, service, result)
        }
        if changed { publish() }
    }

    /// Opens a connection to the service to learn its address and port, then closes it.
    /// IPv4 first: IPv6 link-local addresses need an interface scope that URLs drop.
    private func resolve(_ key: String, _ service: PrinterService, _ result: NWBrowser.Result) {
        guard case .service(let name, _, _, _) = result.endpoint else { return }
        let txt: [String: String] = if case .bonjour(let record) = result.metadata { record.dictionary } else { [:] }

        let parameters = NWParameters.tcp
        if let ip = parameters.defaultProtocolStack.internetProtocol as? NWProtocolIP.Options { ip.version = .v4 }
        let connection = NWConnection(to: result.endpoint, using: parameters)
        resolving[key] = connection
        connection.stateUpdateHandler = { [weak self, weak connection] state in
            guard let self, let connection else { return }
            switch state {
            case .ready:
                if case .hostPort(let host, let port)? = connection.currentPath?.remoteEndpoint {
                    self.announcements[key] = ServiceAnnouncement(name: name, service: service, host: Self.text(host), port: Int(port.rawValue), txt: txt)
                    self.publish()
                }
                connection.cancel()
                self.resolving[key] = nil
            case .failed, .cancelled:
                if self.resolving[key] === connection { self.resolving[key] = nil }
            default:
                break
            }
        }
        connection.start(queue: queue)
        queue.asyncAfter(deadline: .now() + 5) { [weak connection] in connection?.cancel() }
    }

    private static func text(_ host: NWEndpoint.Host) -> String {
        switch host {
        case .ipv4(let address): "\(address)"
        case .ipv6(let address): "\(address)".split(separator: "%").first.map(String.init) ?? "\(address)"
        case .name(let name, _): name
        @unknown default: "\(host)"
        }
    }

    private func publish() {
        guard !stopped else { return }
        onChange(DiscoveredPrinter.merge(Array(announcements.values)))
    }
}
