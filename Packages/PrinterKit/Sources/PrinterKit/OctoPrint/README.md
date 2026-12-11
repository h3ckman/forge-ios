<!-- SPDX-License-Identifier: MPL-2.0 -->
# OctoPrint connector

`OctoPrintConnection` and `OctoPrintAppKeys`: printers driven by [OctoPrint](https://octoprint.org) (forge D-39, tier 1, public beta).

**API source:** OctoPrint's published documentation, <https://docs.octoprint.org/en/master/> (REST API: General, Authentication, Files, Job, Printer, Data model, Settings; Push API; the bundled AppKeys plugin). Written from the docs, not from OctoPrint's AGPL source. **Checked:** 2026-12-10 (the `master` docs; `/en/latest/` returned 404 that day).

| Capability | OctoPrint |
|---|---|
| Auth | AppKeys (`/plugin/appkeys/probe`, `request`, poll `request/<app_token>`: 202 pending, 200 key, 404 denied) → `X-Api-Key` |
| Snapshot | Push socket: SockJS raw WebSocket `/sockjs/websocket`, `subscribe`, then `{"auth": "user:session"}` from a passive `POST /api/login`; `current`/`history` pushes → state flags, job, progress, `temps` |
| `FileUploading` | `POST /api/files/local` (multipart: `file`, `path`, `select`/`print`), `GET /api/files/local?recursive=true`, `DELETE /api/files/local/<path>` |
| `JobControlling` | `POST /api/files/local/<path>` `{"command":"select","print":true}`; `POST /api/job` `pause` (`action` pause/resume), `cancel` |
| `EmergencyStopping` | **Not adopted.** OctoPrint has no stop that bypasses the serial queue; `M112` through `/api/printer/command` is queued like any line |
| `TemperatureControlling` | `/api/printer/tool` (`targets`), `/api/printer/bed`, `/api/printer/chamber` |
| `MotionControlling` | `/api/printer/printhead` `jog`/`home`, `/api/printer/tool` `extrude` (refused below 170 °C), `M18` |
| `GCodeConsole` | `POST /api/printer/command` `{"commands":[…]}`; lines arrive in the push `logs` |
| `Webcams` | `GET /api/settings` → `webcam` (`webcams[]` on 1.9+, else `streamUrl`/`snapshotUrl`) |
| `JobHistory` | Each file's `prints.last` (OctoPrint keeps no job log of its own) |

**Not in the docs, taken from SockJS's conventions:** the raw WebSocket path `/sockjs/websocket` and its unframed JSON messages (framed `a[…]` messages are accepted too). **Not yet checked against a real OctoPrint:** the recorded sessions in `Tests/PrinterKitTests/Sessions/octoprint/` are written from the docs; replace them with recordings from a real instance (forge-ios#10).
