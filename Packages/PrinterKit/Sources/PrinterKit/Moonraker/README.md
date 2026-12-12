<!-- SPDX-License-Identifier: MPL-2.0 -->
# Moonraker connector

`MoonrakerConnection`: Klipper printers through [Moonraker](https://github.com/Arksine/moonraker), on stock Klipper printers (Qidi, Sovol, Elegoo Neptune 4, Snapmaker U1…) or any printer with a Klipper Pi (forge D-39, tier 1).

**API source:** Moonraker's published documentation, <https://moonraker.readthedocs.io/en/latest/web_api/> (JSON-RPC over `/websocket`, API version 1.5, Moonraker v0.9), and Klipper's status reference, <https://www.klipper3d.org/Status_Reference.html>. Written from the docs, not from Moonraker's GPL source. **Checked:** 2026-12-10.

| Capability | Moonraker / Klipper |
|---|---|
| Snapshot | `printer.objects.subscribe` + `notify_status_update` diffs, merged; heaters (`extruder*`, `heater_bed`, `heater_generic *`), fans and `exclude_object` found with `printer.objects.list` |
| `FileUploading` | `POST /server/files/upload` (multipart, SHA-256 `checksum`), `server.files.list`, `server.files.delete_file` |
| `JobControlling` | `printer.print.start/pause/resume/cancel` |
| `EmergencyStopping` | `printer.emergency_stop` (immediate; never a queued `M112`) |
| `TemperatureControlling` | `SET_HEATER_TEMPERATURE HEATER=… TARGET=…` |
| `MotionControlling` | `G28`, relative `G1` inside `SAVE_GCODE_STATE`/`RESTORE_GCODE_STATE`, `M84`; extrusion refused below 170 °C |
| `GCodeConsole` | `printer.gcode.script` + `notify_gcode_response` |
| `MacroRunning` | `gcode_macro` objects (names starting with `_` hidden); recovery: `printer.firmware_restart`, `printer.restart` |
| `Webcams` | `server.webcams.list` (when the `webcam` component is loaded) |
| `ExcludingObjects` | `exclude_object` + `EXCLUDE_OBJECT NAME=…` (when the printer has it) |
| `JobHistory` | `server.history.list` (when the `history` component is loaded); `hostStatus` keeps Moonraker's own status (`klippy_shutdown`, `interrupted`…) |
| `LogReading` | `server.files.list` with `root: logs`; `GET /server/files/logs/<file>` with `Range: bytes=-N` for the end of a long log and `Range: bytes=a-b` for what's before it (Moonraker answers `206` with `Content-Range`; a host that ignores the range sends the whole file, cut to the same bytes); `logURL` is that address for a browser |

Klipper's object names stay in this folder: everything else sees `PrinterSnapshot`. Recorded sessions: `Tests/PrinterKitTests/Sessions/moonraker/`.
