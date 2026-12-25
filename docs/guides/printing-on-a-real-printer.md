# Printing on a real printer: what Alex checks on the Ender

**Status:** to do with Alex at the printer ([h3ckman/forge-ios#22](https://github.com/h3ckman/forge-ios/issues/22)), on a build that has printing from the plate fixed ([h3ckman/forge-ios#460](https://github.com/h3ckman/forge-ios/issues/460)); steps in the rebuilt screens' words ([h3ckman/forge-ios#415](https://github.com/h3ckman/forge-ios/issues/415)) · **Updated:** 2026-12-24

The printing flow (saved printers, Add Printer's search, Before Printing, the plate's Print and Upload Only; [#18](https://github.com/h3ckman/forge-ios/issues/18), [#19](https://github.com/h3ckman/forge-ios/issues/19), [#27](https://github.com/h3ckman/forge-ios/issues/27)) is tested on PrinterKit's Moonraker mock, its recorded sessions and fake printers in the app's tests and snapshots ([`app/overview.md`](../app/overview.md), Printer tab). Nothing in those tests reaches a printer. These are the checks only the real Klipper printer can answer. Claude never runs the steps that move the printer or start a print: Alex does them, at the printer (forge `AGENTS.md`, D-17).

## Without moving anything
1. **Search with zeroconf off.** Settings › Printers › *Add Printer* (or *Set Up a Printer* on the empty Printer tab). After about 6 s, *No Printers Found* appears with *Moonraker's Zeroconf Documentation* and *Why a Printer Doesn't Show Up*. *Enter an Address* with the connector *Klipper (Moonraker)* and `forge-pi.local` (or the IP) saves the printer, and the Printer tab connects.
2. **Search with zeroconf on.** With `[zeroconf]` in `moonraker.conf` (Alex adds it; Thingforge doesn't), the Pi shows up under *On This Network* within seconds, with the right address and port. Choosing it opens the form with the address filled in.
3. **Local Network denied.** Turn off Local Network for Thingforge in iOS Settings: Add Printer says Thingforge needs Local Network access and offers *Open Settings*.
4. **Several printers.** Add a second (an OctoPrint, or the same Pi under another name); switch between them in Settings › Printers and in the Printer tab's title menu; edit one; forget one with a swipe (an OctoPrint's API key goes from the Keychain too).
5. **Before Printing follows the printer.** With the printer idle and cold, slice a model on the plate, then *Print…* › *Print*: *Printer Ready* and *Heaters Off* pass, *Bed Clear* and *Filament Loaded* wait for ticks, and the webcam picture shows if a camera is set up. Preheat the bed from Mainsail: *Heaters Off* turns into a warning to tick. The *Nozzle* and *Material* checks match the printer's *On the Printer Now*. On an iPad, change the plate with Before Printing open beside it: the page says the plate changed and *Start Print* stays off; slice again, and it says to go back for the new slice.
6. **Upload without starting.** The plate's *Print…* › *Upload Only*: the file appears in Mainsail's G-code files, nothing starts, and the message says where it is.
7. **Errors.** Wrong address: the Printer tab says to check that it's on, on the same network, and the address. Stop Moonraker (`sudo systemctl stop moonraker`) while Before Printing is open: *Printer Ready* fails and *Start Print* stays off.

## With Alex at the printer
8. **Print.** Bed clear, filament loaded, a small test file: tick both, *Start Print*. The print starts once, the Printer tab follows it, the Live Activity starts, and the first time the notification primer asks about notifications.
9. **Busy printer.** While it prints, open Before Printing for another file: *Printer Ready* fails ("The printer is printing something else."); there's no way to start.
10. **Changed mind.** Open Before Printing, then start a print from Mainsail before pressing *Start Print*: Thingforge uploads, sees the printer busy, starts nothing, and says the file is on the printer.
11. **Emergency stop.** During a print, *Emergency Stop* asks "Stop the printer now?" and then sends `printer.emergency_stop`; Klipper shuts down at once (not after queued moves), and the tab offers *Restart Firmware*.

Record what differs in [#22](https://github.com/h3ckman/forge-ios/issues/22); its `pk-probe --record` sessions replace the hand-written ones.
