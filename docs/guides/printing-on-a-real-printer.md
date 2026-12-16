# Printing on a real printer: what Alex checks on the Ender

**Status:** to do with Alex at the printer ([h3ckman/forge-ios#22](https://github.com/h3ckman/forge-ios/issues/22)) · **Updated:** 2026-12-11

The beta's printing flow (saved printers, discovery, the preflight, Upload and print; [#18](https://github.com/h3ckman/forge-ios/issues/18), [#19](https://github.com/h3ckman/forge-ios/issues/19), [#27](https://github.com/h3ckman/forge-ios/issues/27)) is tested on PrinterKit's Moonraker mock, its recorded sessions and fake printers in the app's tests and snapshots ([`app/overview.md`](../app/overview.md), Printer tab). Nothing in those tests reaches a printer. These are the checks only the real Klipper printer can answer. Claude never runs the steps that move the printer or start a print: Alex does them, at the printer (forge `CLAUDE.md`, D-17).

## Without moving anything
1. **Discovery with zeroconf off.** Settings › Printers › Add a printer. After about 6 s, *No printers found* appears with the Moonraker docs link and the help page; entering `forge-pi.local` (or the IP) under *Moonraker* saves the printer and the Printer tab connects.
2. **Discovery with zeroconf on.** With `[zeroconf]` in `moonraker.conf` (Alex adds it; Thingforge doesn't), the Pi shows up under *On this network* within seconds, with the right address and port. Choosing it opens the form with the address filled in.
3. **Local Network denied.** Turn off Local Network for Thingforge in iOS Settings: Add a printer says so and offers *Open Settings*.
4. **Several printers.** Add a second (an OctoPrint, or the same Pi under another name); switch between them in Settings › Printers and in the Printer tab's title menu; edit one; forget one (its API key goes too).
5. **Preflight checks follow the printer.** With the printer idle and cold, open *Upload and print…* from a slice: *Printer ready* and *Heaters off* pass, the bed and filament wait for ticks, the webcam picture shows if a camera is set up. Preheat the bed from Mainsail: *Heaters off* turns into a warning to tick. The nozzle and material checks match the record.
6. **Upload without starting.** The file appears in Mainsail's G-code files, nothing starts, and the message says where it is.
7. **Errors.** Wrong address: the Printer tab says to check that it's on, on the same network, and the address. Stop Moonraker (`sudo systemctl stop moonraker`) while the preflight is open: *Printer ready* fails and *Start print* stays off.

## With Alex at the printer
8. **Upload and print.** Bed clear, filament loaded, a small test file: tick both, *Start print*. The print starts once, the Printer tab follows it, the Live Activity starts.
9. **Busy printer.** While it prints, open the preflight for another file: *Printer ready* fails ("printing something else"); there's no way to start.
10. **Changed mind.** Open the preflight, then start a print from Mainsail before pressing *Start print*: Thingforge uploads, sees the printer busy, starts nothing, and says the file is on the printer.
11. **Emergency stop.** During a print, the E-stop (hold to confirm) sends `printer.emergency_stop`; Klipper shuts down at once (not after queued moves), and the tab offers *Restart firmware*.

Record what differs in [#22](https://github.com/h3ckman/forge-ios/issues/22); its `pk-probe --record` sessions replace the hand-written ones.
