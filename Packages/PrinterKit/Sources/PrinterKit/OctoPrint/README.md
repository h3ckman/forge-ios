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

**Not in the docs, taken from SockJS's conventions and confirmed on real servers:** the raw WebSocket path `/sockjs/websocket` and its unframed JSON messages (framed `a[…]` messages are accepted too).

## Checked against real servers
**2026-12-26, OctoPrint 2.0.3 and 1.11.8**, each with its built-in virtual printer ([h3ckman/forge-ios#22](https://github.com/h3ckman/forge-ios/issues/22)). `LiveOctoPrintTests` tries every capability above on both: a key through AppKeys (approved and denied), a wrong key, upload with and without starting, list, delete, start, pause, resume, cancel, temperatures, home, jog, a console line, history, how a print ends (finished, cancelled, a firmware error while printing or paused), and a reconnect after the server restarts. The sessions in `Tests/PrinterKitTests/Sessions/octoprint/` named after a version were recorded there; `by-hand.json` holds what those servers couldn't show and says why.

**Not checked on a real server:** a camera that's set up (the servers had none), extruding, a chamber heater, and a printer that reports its firmware's name.

What the servers do that the docs don't say, and the connector handles:

| The server | The connector |
|---|---|
| Pushes `connected` as soon as the socket opens, before anything is asked | The transport reads from the start: `URLSession` holds back a ping's answer while a message is unread |
| Starts every new socket with up to 300 old console lines (`history`) | They aren't console events |
| Answers a resume sent while it's still pausing with 204, then ignores it | A print is `.paused` only once `paused` is on; until then it's `.printing` |
| Lists a `chamber` with empty values on a printer that has none | Not a heater |
| After a firmware error, says "Offline after error" with the reason in `state.error` | The state's message has both |
| After a cancel, its state only says "Operational", with the file still chosen; `PrintCancelling` always comes first, with `firmwareError` when the printer's error caused it | That event makes the job `.cancelled`, or `.error` with the printer's words, until the next print starts |
| After a firmware error, drops the file and closes the port; it sends no `PrintFailed` if the print was paused | A print whose port closes is `.error`, with the file it had and `state.error` as its message, but only when the connector saw it running on the same socket. After `PrintDone` it's `.complete` and after `PrintCancelling` `.cancelled`, also when the port closes before the next push (tested by hand-written pushes; no server has shown it) |
| With the serial port closed, 2.0.3 names no current printer profile | The preferred profile gives `printerModel` |
| With no camera set up, still lists one without addresses | Not a webcam |
| Turns down a third key request within a short time with 429 | `.notAllowed` with the server's words |
| Marks console lines `>>>` and `<<<` in 2.0.3, `Send:` and `Recv:` in 1.11.8 | Passed on as they come |

A cancelled print is only marked as not successful, so the history can't tell it from a failed one.

If the connection is down when a print ends, or when its cancel begins, the print is never called cancelled or failed: OctoPrint doesn't say afterwards how it ended. It's `.complete` when the file is still there at 100 %, and otherwise only over.
