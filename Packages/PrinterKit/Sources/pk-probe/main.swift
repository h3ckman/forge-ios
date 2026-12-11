// SPDX-License-Identifier: MPL-2.0
//
// pk-probe: a read-only check of a printer host from the terminal.
//
//   swift run pk-probe <url> [--connector moonraker|octoprint] [--api-key KEY] [--seconds N]
//
// It connects, prints the identity and capabilities the connector reports, then the
// neutral snapshots for a few seconds. It never sends anything that moves the
// printer, heats it, or starts a print. Moonraker: identify, server.info,
// printer.info, printer.objects.list, printer.objects.subscribe. OctoPrint:
// GET /api/version and /api/connection, a passive login, and the push socket.
// The API key can also come from MOONRAKER_API_KEY or OCTOPRINT_API_KEY.
import Foundation
import PrinterKit

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("pk-probe: \(message)\n".utf8))
    exit(1)
}

let usage = "usage: pk-probe <url> [--connector moonraker|octoprint] [--api-key KEY] [--seconds N]"
var arguments = Array(CommandLine.arguments.dropFirst())
var urlString: String?
var connector = ConnectorID.moonraker
var apiKey: String?
var seconds = 5.0

while !arguments.isEmpty {
    let argument = arguments.removeFirst()
    switch argument {
    case "--api-key":
        guard !arguments.isEmpty else { fail(usage) }
        apiKey = arguments.removeFirst()
    case "--connector":
        guard !arguments.isEmpty else { fail(usage) }
        connector = ConnectorID(arguments.removeFirst().lowercased())
    case "--seconds":
        guard !arguments.isEmpty, let value = Double(arguments.removeFirst()), value >= 0 else { fail(usage) }
        seconds = value
    case "-h", "--help":
        print(usage)
        exit(0)
    default:
        guard urlString == nil else { fail(usage) }
        urlString = argument
    }
}
guard let urlString else { fail(usage) }

let endpoint: PrinterEndpoint
do {
    endpoint = try PrinterEndpoint(urlString)
} catch {
    fail(error.localizedDescription)
}

let environment = ProcessInfo.processInfo.environment
let connection: any PrinterConnection
switch connector {
case .moonraker:
    connection = MoonrakerConnection(configuration: .init(
        endpoint: endpoint,
        apiKey: apiKey ?? environment["MOONRAKER_API_KEY"],
        client: ClientInfo(name: "pk-probe", version: PrinterKitInfo.version, kind: .other, url: PrinterKitInfo.url),
        reconnect: .never
    ))
case .octoPrint:
    guard let key = apiKey ?? environment["OCTOPRINT_API_KEY"] else { fail("OctoPrint needs --api-key or OCTOPRINT_API_KEY") }
    connection = OctoPrintConnection(configuration: .init(endpoint: endpoint, apiKey: key, reconnect: .never))
default:
    fail("unknown connector \(connector); use moonraker or octoprint")
}

func show(_ value: Any?) -> String {
    guard let value else { return "-" }
    if let double = value as? Double { return String(format: "%.2f", double) }
    return "\(value)"
}

print("Connecting to \(endpoint.baseURL.absoluteString) (\(connector))…")
do {
    try await connection.connect()
} catch {
    fail("couldn't connect: \(error.localizedDescription)")
}

let identity = await connection.identity
print("""

identity
  connector:    \(identity.connector)
  host:         \(show(identity.host))
  firmware:     \(show(identity.firmware))
  printer:      \(show(identity.printerModel))
  hostname:     \(show(identity.hostname))
capabilities:   \(await connection.capabilities.map(\.rawValue).sorted().joined(separator: ", "))
""")

print("\nSnapshots for \(show(seconds)) s:")
let watcher = Task {
    for await snapshot in await connection.snapshots() {
        let heaters = snapshot.heaters.map { "\($0.name) \(show($0.actual))/\(show($0.target))" }.joined(separator: " · ")
        let position = snapshot.position.map { "\(show($0.x)),\(show($0.y)),\(show($0.z))" } ?? "-"
        print(
            "  firmware \(snapshot.firmware)"
                + " · job \(snapshot.job.map { "\($0.state)" } ?? "-") \(snapshot.job?.file.map { "'\($0)'" } ?? "")"
                + " · progress \(show(snapshot.progress.map { $0 * 100 }))%"
                + " · \(heaters.isEmpty ? "no heaters" : heaters)"
                + " · pos \(position)"
                + " · fans \(snapshot.fans.map { "\($0.name) \(show($0.speed.map { $0 * 100 }))%" }.joined(separator: ", "))"
        )
    }
}
try? await Task.sleep(for: .seconds(seconds))
watcher.cancel()
await connection.disconnect()
print("Done.")
