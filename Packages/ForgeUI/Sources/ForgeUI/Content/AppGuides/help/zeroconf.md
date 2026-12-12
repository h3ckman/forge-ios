# Turn on zeroconf
Thingforge finds Klipper printers when Moonraker announces them on your network. Moonraker does that only when its configuration, `moonraker.conf`, has a `[zeroconf]` section. Thingforge's own printer setup adds it; many other Klipper installs leave it out, so the printer doesn't show up by itself.

## Enter the address instead
You don't need zeroconf. In **Add a printer**, choose Moonraker under **Enter it yourself** and type the printer's address, such as `printer.local` or its IP address.

## Turn it on
Thingforge can't see or change your printer's configuration. Whoever looks after the printer can add the section; Moonraker's documentation explains it under [zeroconf](https://moonraker.readthedocs.io/en/latest/configuration/#zeroconf). Once Moonraker has restarted with it, the printer appears in **Add a printer** within a few seconds.
