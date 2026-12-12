# Printers
Thingforge connects to printers on your own network, or works with none at all.

## With no printer
Slice in Thingforge, then save the G-code to Files or an SD card, or share it. Start the print on the printer. This works with any printer.

## Klipper (Moonraker) and OctoPrint
Thingforge finds these printers on your network and shows their status, temperatures and the current job. Starting a print always goes through a quick check first: the file, the printer and the bed.

1. Open Settings › Printers and tap **Add a printer**.
2. Pick your printer from the list, or enter its address.
3. For OctoPrint, add an API key from OctoPrint's settings. It's kept in this device's Keychain.

Not in the list? See [turning on zeroconf](forge-help://zeroconf).

The first time Thingforge looks for printers, your device asks whether Thingforge may use the local network. Thingforge needs that to find and talk to your printer.
