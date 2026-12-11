<!-- SPDX-License-Identifier: MPL-2.0 -->
# Printer doctor fixtures

**`ender-min-extrude/`** — real logs from Alex's Ender 3 Pro (Klipper v0.14, Moonraker v0.11), read over Moonraker's API on 2026-12-11 (read-only). Cut to the parts the checks read and anonymised: IP addresses, host names, serial-device ids, home folders, Moonraker's machine report, and personal names in file names removed, with the same rules as `Anonymizer`.

- `klippy.log`: one completed print, two cancelled from the web interface, and the 221-minute print Klipper stopped with `Extrude below minimum temp` after the hotend reading fell 197 → 170 °C at full power (`on_error_gcode = CANCEL_PRINT`, so the history says *cancelled*); then Klipper's restart (`Start printer at …`, the clock anchor).
- `moonraker.log`: the same day: job starts, both `Requesting job cancel...` lines, none for the error.
- `history.json`: the `server/history/list` reply for those jobs, trimmed to the fields `JobRecord` reads.

Known answers: the latest finished job ended from a Klipper error, a sensor fault; the two earlier cancels were requests; glitches on `extruder` only; no MCU trouble.

**`mcu-faults/klippy.log`** — written by hand in Klipper's log format (no real log of these faults yet): six resends mid-print, then `Timeout with MCU` and `Lost communication with MCU 'mcu'`; after a restart, `MCU 'mcu' shutdown: Timer too close`.
