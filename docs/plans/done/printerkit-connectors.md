# Plan: PrinterKit connectors and capabilities (D-39)

**Status:** done (2026-12-11)

**Outcome:** connectors and capabilities landed in PR [#13](https://github.com/h3ckman/forge-ios/pull/13) (Moonraker, OctoPrint, Export, `PrinterKitConformance`), printer records, discovery and the preflight in PR [#24](https://github.com/h3ckman/forge-ios/pull/24). What lasts is in `docs/ios-app.md`, `Packages/README.md`, `Packages/PrinterKit/README.md`, and forge `docs/architecture.md` and `docs/data-layout.md` (the hardware snapshot). Still open: real recorded sessions ([#22](https://github.com/h3ckman/forge-ios/issues/22)) and more connectors ([#23](https://github.com/h3ckman/forge-ios/issues/23)).

Work: [forge-ios#9](https://github.com/h3ckman/forge-ios/issues/9) (refactor), [forge-ios#10](https://github.com/h3ckman/forge-ios/issues/10) (Export and OctoPrint connectors), [#18](https://github.com/h3ckman/forge-ios/issues/18) and [#19](https://github.com/h3ckman/forge-ios/issues/19) (records, discovery, preflight). Decision: forge D-39 (supersedes D-04); safety: D-17's 2026-12-10 update; publishing PrinterKit early: D-35's update. Written 2026-12-10.

## Why now
`PrinterKit` is Moonraker-shaped: `PrinterHost` exposes `objectNames()`, `queryObjects(_:)`, Moonraker file roots (`files(root:)`), Klipper lifecycle events (`klippyReady`, `klippyShutdown`), and a `runGCode` that "returns when Klipper has finished it". `PrinterState` follows Klipper's object reference (`extruder`, `heaterBed`, `virtualSDCard`, `print_stats`, `webhooks`). Only two app files use these types, so this is the cheapest the change will ever be.

## Target model (`PrinterKit`, MPL-2.0, still portable)
- **`PrinterConnection`,** the core every connector implements: `connect()`, `disconnect()`, `connectionState`, `snapshots()` (an `AsyncStream<PrinterSnapshot>`, multicast like today's `states()`), `events()` (neutral: connection, firmware ready or halted, console line, files changed, `vendor(...)`), `capabilities`, and `identity` (connector, printer model, firmware and host versions).
- **Capability protocols,** adopted only where real. The UI asks `connection as? JobControlling`, never which connector it is:

| Protocol | Moonraker connector maps it to |
|---|---|
| `FileUploading` | `POST /server/files/upload` with checksum; `files()` and delete |
| `JobControlling` | `printer.print.start/pause/resume/cancel` |
| `EmergencyStopping` | `printer.emergency_stop` (immediate only; a queued `M112` never qualifies) |
| `TemperatureControlling` | `SET_HEATER_TEMPERATURE` per heater, addressed by the snapshot's heater id |
| `MotionControlling` | home, jog, motors off, extrude/retract (hot only) |
| `GCodeConsole` | `printer.gcode.script` + `notify_gcode_response` |
| `MacroRunning` | `gcode_macro` objects; `FIRMWARE_RESTART` becomes a named recovery action here |
| `Webcams` | `server.webcams.list` |
| `ExcludingObjects` | `exclude_object` + `EXCLUDE_OBJECT` |
| `MaterialSystem` | (none on stock Klipper; AMS, CFS, MMU later) |
| `JobHistory` | `server.history.list` (only when the component is loaded) |

- **`PrinterSnapshot`,** neutral: `heaters: [Heater]` with a role (`.nozzle(n)`, `.bed`, `.chamber`, `.other(name)`), actual and target; `job` (state, file, elapsed, printing time, filament used, layer n of m); `progress`; `position`; `fans`; `materialSlots`; `firmwareState` (ready, starting, halted with message); plus `vendorRaw: [String: JSONValue]`. Klipper object names, `KlippyState`, `PrintStats` and the merge of `notify_status_update` diffs move inside the Moonraker connector (`MoonrakerConnection`, today's `MoonrakerHost`), which builds snapshots from them.
- **Printer record** (`PrinterRecord`, portable), joining three things that are blurred today: the **machine definition** (bed, kinematics, G-code flavour; from the engine's profile), the **connection** (connector id, address; credentials in the Keychain through the app), and the **hardware snapshot** (`hardware.md` in each slice folder; forge `docs/architecture.md`). Discovery proposes the machine profile (Moonraker's `axis_maximum`, PrusaLink's printer type, Bambu's model).
- **Discovery:** a `PrinterDiscovery` protocol with Bonjour/mDNS (Moonraker, OctoPrint, PrusaLink), SSDP (Bambu) and UDP probes (SDCP) behind it, plus manual entry and QR codes. Apple-only browsing (`NWBrowser`) lives in an app-side adapter so PrinterKit stays portable; the app adds `NSBonjourServices` when it lands.
- **Printer conformance kit** (`PrinterKitConformance`, like SlicerKit's): recorded sessions per connector (the JSON fixtures in `Tests/PrinterKitTests/Fixtures` are the first), a replaying mock `Transport`, and shared tests every connector passes for each capability it claims (state mapping, upload, job control, E-stop immediacy, reconnect). A new connector is then a self-contained contribution with its recordings (D-43). `pk-probe` gains a `--record` mode for read-only sessions against a real printer.

## Steps (each one builds, tests, and keeps the Printer tab working)
1. Add `PrinterSnapshot`, `PrinterConnection` and the capability protocols beside the old types; `MoonrakerHost` conforms and maps `PrinterState` → `PrinterSnapshot`. Tests: snapshot mapping from the existing fixtures.
2. Adapt the app (below) to `any PrinterConnection` + capabilities.
3. Make `PrinterState`, `objectNames`, `queryObjects`, `files(root:)` and the klippy events internal to the Moonraker connector; rename to `MoonrakerConnection`; delete `PrinterHost`. Update `pk-probe`.
4. Extract the conformance kit and record sessions; the Moonraker connector passes it on macOS and Linux.
5. Printer record and discovery (Bonjour first, manual entry and QR kept).
6. Connectors, in order: **Export** (tier 0) and **Moonraker** for the start, **OctoPrint** for the public beta ([forge-ios#10](https://github.com/h3ckman/forge-ios/issues/10)), **PrusaLink** next, **Elegoo SDCP** and **Bambu LAN** (Developer Mode only, opt-in, never defeating Bambu's authorization) later. Each records its API source and date in its README.

## The two app files to adapt
- **`App/Sources/Printer/PrinterStore.swift`:** holds `any PrinterConnection` instead of `MoonrakerHost`; builds it from a printer record through a small connector factory (today: `MoonrakerEndpoint` + `ClientInfo`); `state: PrinterState` becomes `snapshot: PrinterSnapshot`; `HeaterID` (`extruder`/`heater_bed` strings) becomes the snapshot's heater ids; `setTarget` goes through `TemperatureControlling`, `pause`/`resume`/`cancel` through `JobControlling`, `emergencyStop` through `EmergencyStopping`, and `firmwareRestart` (raw `FIRMWARE_RESTART`) through the connector's recovery action; `progress` and `timeLeft` read the neutral job and progress (the `virtual_sdcard`/M73 fallback moves into the connector).
- **`App/Sources/Printer/PrinterView.swift`:** shows each section only when its capability exists (job controls, temperatures, E-stop's `HoldToStopButton`); the klippy message and shutdown banner read `firmwareState`; heater rows come from `snapshot.heaters` by role instead of fixed `extruder`/`heaterBed`; the preflight (D-17) asks only what the connector can check. Previews add an "export only" printer and a read-only one.

## Done when
Klipper names appear only inside the Moonraker connector · the Printer tab works unchanged against Moonraker and degrades to "export only" · the conformance kit passes on recorded sessions on macOS and Linux · `pk-probe` still works · previews at every layout class · forge `docs/architecture.md` and `Packages/README.md` describe the new model. Then PrinterKit can be published early once a second connector passes the kit (D-35).
