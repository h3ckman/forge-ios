<!-- SPDX-License-Identifier: MPL-2.0 -->
# PrinterKit

Printers through **connectors with capabilities** (forge D-39). Foundation and Swift concurrency only; builds and tests on Linux (D-29). MPL-2.0.

- **`PrinterConnection`**, the core every connector implements: `connect()`, `disconnect()`, `connectionState`, `snapshots()`, `events()`, `capabilities`, `identity`.
- **Capability protocols**, adopted only where real: `FileUploading`, `JobControlling`, `EmergencyStopping` (immediate stops only; a queued `M112` never qualifies), `TemperatureControlling`, `MotionControlling`, `GCodeConsole`, `MacroRunning`, `Webcams`, `ExcludingObjects`, `MaterialSystem`, `JobHistory`. Ask for a capability, never for a connector: `if await c.capabilities.contains(.jobControlling), let jobs = c as? any JobControlling { … }`.
- **`PrinterSnapshot`**, neutral: firmware state, heaters with roles (nozzle *n*, bed, chamber, other), job, progress, position, fans, material slots, print objects, and `vendorRaw` for the rest.
- **`PrinterRecord`**, a saved printer: the machine definition (model, build volume, kinematics, G-code flavour), the connection (connector and address; secrets stay in the platform's keychain), and the hardware snapshot (nozzle, loaded material, build plate). `PrinterRecords` holds several, the selected one, and the migration of an app's single saved printer.
- **Discovery:** `PrinterDiscovery` is the platform's browser (Bonjour on Apple platforms); `PrinterService` names the DNS-SD types (`_moonraker._tcp`, `_octoprint._tcp`, `_prusalink._tcp`) and `DiscoveredPrinter.merge` turns a host's several announcements into one printer (PrusaLink also announces `_octoprint._tcp`).
- **Preflight** (forge D-17): `Preflight` builds the checklist before a remote start from what the connection can tell (ready, heaters, nozzle, material and bed against the record, plus the bed-clear and filament confirmations, with the webcam where there is one). Only a passing, confirmed preflight hands out a `Clearance`, and `PrintStart.uploadAndPrint` needs one; it checks the printer again right before starting.

| Connector | Tier | README |
|---|---|---|
| `ExportConnection` | 0: Files, an SD card, the share sheet | [Export](Sources/PrinterKit/Export/README.md) |
| `MoonrakerConnection` | 1: Klipper printers, any Pi | [Moonraker](Sources/PrinterKit/Moonraker/README.md) |
| `OctoPrintConnection` | 1: OctoPrint | [OctoPrint](Sources/PrinterKit/OctoPrint/README.md) |

## Adding a connector
1. A folder under `Sources/PrinterKit/<Connector>/` with the connection and a `README.md` naming its API source and the date it was checked. Documented or community-documented APIs only (D-39), and nothing derived from AGPL or GPL code (D-23).
2. Recorded sessions under `Tests/PrinterKitTests/Sessions/<connector>/`: plain JSON, the host's side of a session plus what the snapshot should say (format in `Sources/PrinterKitConformance/RecordedSession.swift`).
3. If the host announces itself, its DNS-SD type in `PrinterService` (and the app's `NSBonjourServices`).
4. A test that runs `PrinterConformance.run(session) { replay, reconnect in … }` for each session. The kit checks identity, that every claimed capability's protocol is adopted, the snapshot, uploads that don't start prints, job control, that an emergency stop gets through while another command is pending and never as `M112`, reconnecting, and disconnecting.

`swift test` here; `swift run pk-probe <url> [--connector moonraker|octoprint]` for a read-only look at a real printer.
