# Turn on zeroconf
Klipper printers announce themselves on the network through Moonraker's **zeroconf**. Thingforge's own printer setup turns it on, but many Klipper installs leave it off, so Thingforge can't find the printer by itself.

## Turn it on
1. Open your printer's web interface (Mainsail or Fluidd) and go to its configuration files.
2. Open `moonraker.conf` and add a line with `[zeroconf]` at the end.
3. Save, then restart Moonraker.

The printer should appear in Thingforge within a few seconds.

## Or enter the address
You don't need zeroconf. In **Add a printer**, choose Moonraker under **Enter it yourself** and type the printer's address, such as `printer.local` or its IP address.

Thingforge never changes your printer's configuration. Moonraker's documentation has more on its [zeroconf section](https://moonraker.readthedocs.io/en/latest/configuration/#zeroconf).
