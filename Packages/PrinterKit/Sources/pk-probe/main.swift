// SPDX-License-Identifier: MPL-2.0
//
// pk-probe: a read-only check of a Moonraker host from the terminal.
//
//   swift run pk-probe ws://forge-pi.local/websocket [--api-key KEY] [--seconds N]
//
// It identifies, prints server.info and printer.info, then prints status updates
// for a few seconds. It never sends anything that moves the printer, heats it,
// or starts a print: only identify, server.info, printer.info,
// printer.objects.list, and printer.objects.subscribe.
// The API key can also come from the MOONRAKER_API_KEY environment variable.
import Foundation
import PrinterKit

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("pk-probe: \(message)\n".utf8))
    exit(1)
}

let usage = "usage: pk-probe <moonraker-url> [--api-key KEY] [--seconds N]"
var arguments = Array(CommandLine.arguments.dropFirst())
var urlString: String?
var apiKey = ProcessInfo.processInfo.environment["MOONRAKER_API_KEY"]
var seconds = 5.0

while !arguments.isEmpty {
    let argument = arguments.removeFirst()
    switch argument {
    case "--api-key":
        guard !arguments.isEmpty else { fail(usage) }
        apiKey = arguments.removeFirst()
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

let endpoint: MoonrakerEndpoint
do {
    endpoint = try MoonrakerEndpoint(urlString)
} catch {
    fail(error.localizedDescription)
}

let host = MoonrakerHost(configuration: .init(
    endpoint: endpoint,
    apiKey: apiKey,
    client: ClientInfo(name: "pk-probe", version: PrinterKitInfo.version, kind: .other, url: PrinterKitInfo.url),
    reconnect: .never
))

func show(_ value: Any?) -> String {
    guard let value else { return "-" }
    if let double = value as? Double { return String(format: "%.2f", double) }
    return "\(value)"
}

print("Connecting to \(endpoint.webSocketURL.absoluteString)…")
do {
    try await host.connect()
} catch {
    fail("couldn't connect: \(error.localizedDescription)")
}
if case .connected(let id) = await host.connectionState {
    print("Identified, connection_id \(show(id))")
}

do {
    let info = try await host.serverInfo()
    print("""

    server.info
      moonraker:   \(show(info.moonrakerVersion))
      api:         \(show(info.apiVersionString))
      klippy:      \(show(info.klippyState?.rawValue)) (connected: \(show(info.klippyConnected)))
      components:  \(info.components.joined(separator: ", "))
      failed:      \(info.failedComponents.isEmpty ? "none" : info.failedComponents.joined(separator: ", "))
      warnings:    \(info.warnings.isEmpty ? "none" : info.warnings.joined(separator: " | "))
    """)
} catch {
    print("server.info failed: \(error.localizedDescription)")
}

do {
    let info = try await host.printerInfo()
    print("""

    printer.info
      state:       \(show(info.state?.rawValue)) \(info.stateMessage.map { "(\($0.trimmingCharacters(in: .whitespacesAndNewlines)))" } ?? "")
      klipper:     \(show(info.softwareVersion))
      hostname:    \(show(info.hostname))
    """)
    let objects = try await host.objectNames()
    print("  objects:     \(objects.count) (\(objects.filter { $0.hasPrefix("gcode_macro ") }.count) macros)")
} catch {
    print("printer.info failed (Klippy may not be ready): \(error.localizedDescription)")
}

print("\nStatus updates for \(show(seconds)) s:")
let watcher = Task {
    for await state in await host.states() {
        let p = state.toolhead.position
        print(
            "  [\(show(state.eventTime))] klippy \(show(state.klippy.state?.rawValue))"
                + " · job \(show(state.print.state?.rawValue)) \(state.print.filename.map { "'\($0)'" } ?? "")"
                + " · progress \(show(state.virtualSDCard.progress.map { $0 * 100 }))%"
                + " · hotend \(show(state.extruder.temperature))/\(show(state.extruder.target))"
                + " · bed \(show(state.heaterBed.temperature))/\(show(state.heaterBed.target))"
                + " · pos \(p.map { "\(show($0.x)),\(show($0.y)),\(show($0.z))" } ?? "-")"
                + " homed \(state.toolhead.homedAxes.map { $0.map(\.rawValue).sorted().joined() } ?? "-")"
                + " · fan \(show(state.fan.speed.map { $0 * 100 }))%"
        )
    }
}
try? await Task.sleep(for: .seconds(seconds))
watcher.cancel()
await host.disconnect()
print("Done.")
