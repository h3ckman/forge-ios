<!-- SPDX-License-Identifier: MPL-2.0 -->
# PrinterKit

Printers through **connectors with capabilities** (forge D-39). Foundation and Swift concurrency only; builds and tests on Linux (D-29). MPL-2.0.

- **`PrinterConnection`**, the core every connector implements: `connect()`, `disconnect()`, `connectionState`, `snapshots()`, `events()`, `capabilities`, `identity`.
- **Capability protocols**, adopted only where real: `FileUploading`, `JobControlling`, `EmergencyStopping` (immediate stops only; a queued `M112` never qualifies), `TemperatureControlling`, `MotionControlling`, `GCodeConsole`, `MacroRunning`, `Webcams`, `ExcludingObjects`, `MaterialSystem`, `JobHistory`, `LogReading` (the host's own logs, read only). Ask for a capability, never for a connector: `if await c.capabilities.contains(.jobControlling), let jobs = c as? any JobControlling { … }`.
- **`PrinterSnapshot`**, neutral: firmware state, heaters with roles (nozzle *n*, bed, chamber, other), job, progress, position, fans, material slots, print objects, and `vendorRaw` for the rest.
- **`PrinterRecord`**, a saved printer: the machine definition (model, build volume, kinematics, G-code flavour), the connection (connector and address; secrets stay in the platform's keychain), and the hardware snapshot (nozzle, loaded material, build plate). `PrinterRecords` holds several, the selected one, and the migration of an app's single saved printer.
- **Discovery:** `PrinterDiscovery` is the platform's browser (Bonjour on Apple platforms); `PrinterService` names the DNS-SD types (`_moonraker._tcp`, `_octoprint._tcp`, `_prusalink._tcp`) and `DiscoveredPrinter.merge` turns a host's several announcements into one printer (PrusaLink also announces `_octoprint._tcp`).
- **Preflight** (forge D-17): `Preflight` builds the checklist before a remote start from what the connection can tell (ready, heaters, nozzle, material and bed against the record, plus the bed-clear and filament confirmations, with the webcam where there is one). Only a passing, confirmed preflight hands out a `Clearance`, and `PrintStart.uploadAndPrint` needs one; it checks the printer again right before starting.

- **Printer doctor** (forge D-50), the `PrinterDoctor` library: deterministic checks over the job history (`JobHistory`) and the host's logs (`LogReading`) that return typed `Finding`s, each with the log lines that show it (`LogRange`). Three checks so far, for Klipper's and Moonraker's logs: what ended a job (`JobEnd`: a cancel request in `moonraker.log`, a Klipper error just before `Exiting SD card print`, run through `on_error_gcode` or not, a shutdown, a restart), heater glitches and swings (`HeaterCheck`, over the once-a-second `Stats` lines), and MCU timing (`MCUCheck`: `Timer too close`, lost communication, resent bytes). `Diagnosis.health` is the worst finding; `Diagnosis.concerns` go to the preflight as `PreflightConcern`s. `LogCollector` reads the end of each log within a byte budget; `Anonymizer` strips addresses, host names and serial ids; `LogInterpreting` is the seam for AI explanations (D-51), not built. Findings carry facts, never sentences: apps word them. Fixtures are anonymised real logs (`Tests/PrinterDoctorTests/Fixtures/README.md`).

| Connector | Tier | README |
|---|---|---|
| `ExportConnection` | 0: Files, an SD card, the share sheet | [Export](Sources/PrinterKit/Export/README.md) |
| `MoonrakerConnection` | 1: Klipper printers, any Pi | [Moonraker](Sources/PrinterKit/Moonraker/README.md) |
| `OctoPrintConnection` | 1: OctoPrint | [OctoPrint](Sources/PrinterKit/OctoPrint/README.md) |

## Adding a connector
1. A folder under `Sources/PrinterKit/<Connector>/` with the connection and a `README.md` naming its API source and the date it was checked. Documented or community-documented APIs only (D-39), and nothing derived from AGPL or GPL code (D-23).
2. Recorded sessions under `Tests/PrinterKitTests/Sessions/<connector>/`: plain JSON, the host's side of a session plus what the snapshot should say (format in `Sources/PrinterKitConformance/RecordedSession.swift`). Record them from a real host, as below; a connector `SessionRecorder` doesn't know needs its rules in `Recorder/RecordingRules.swift`.
3. If the host announces itself, its DNS-SD type in `PrinterService` (and the app's `NSBonjourServices`).
4. A test that runs `PrinterConformance.run(session) { replay, reconnect in … }` for each session. The kit checks identity, that every claimed capability's protocol is adopted, the snapshot, uploads that don't start prints, job control, that an emergency stop gets through while another command is pending and never as `M112`, reconnecting, and disconnecting.

`swift test` here; `swift run pk-probe <url> [--connector moonraker|octoprint] [--doctor]` for a read-only look at a real printer (`--doctor` adds the printer doctor's findings), or `swift run pk-probe doctor <folder>` on logs saved from one.

## Recording a session
`swift run pk-probe <url> --connector octoprint --record <file>.json` watches a real host for a few seconds (`--seconds`), reads its files, cameras and history, and writes a recorded session. The key comes from `OCTOPRINT_API_KEY` or `MOONRAKER_API_KEY`.

- **It only reads.** `SessionRecorder` sits between the connector and the network and turns down everything else before it's sent. A recording made this way passes `PrinterConformance.runReadOnly`; the whole kit also needs the host's answers to an upload and the job commands, which only tests against a virtual printer may record (`allowing: .readsAndCommands`).
- **It holds nothing personal.** Only the fields the connector reads are kept, by name (`RecordingRules`), and keys, names, addresses and paths become neutral ones, the same one each time (`NeutralNames`). A field a new version adds is left out until it's allowed.
- **It plays back.** `pk-probe` replays the session before writing it, and writes nothing if the connector reports something else than it did live. Check `expect` against the host's own screen all the same: it's what the connector reported, which may be wrong.

## Live tests
`LiveOctoPrintTests` runs the OctoPrint connector against a running OctoPrint with its virtual printer, and records the sessions in the repo. `swift test` skips it unless the environment names a server:

| Variable | What it holds |
|---|---|
| `PRINTERKIT_LIVE_OCTOPRINT` | The server's address, on `127.0.0.1` only |
| `PRINTERKIT_LIVE_OCTOPRINT_KEY_FILE` | A file holding an administrator's API key |
| `PRINTERKIT_LIVE_RECORD_TO` | Optional: a folder for the recorded sessions |
| `PRINTERKIT_LIVE_RESTART=1` | Optional: also waits for you to restart the server |

These tests upload, heat, move and print, so they refuse any other host, and open only the virtual printer's port (`VIRTUAL`). Last run: 2026-12-26, on OctoPrint 2.0.3 and 1.11.8 ([what they showed](Sources/PrinterKit/OctoPrint/README.md#checked-against-real-servers)).
