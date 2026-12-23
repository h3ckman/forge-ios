# Printers
Thingforge talks to printers on your own network, or works with none at all.

## With no printer
Slice in Thingforge, then save the G-code to Files or an SD card, or share it, and start the print on the printer. This works with any printer. The Printer tab offers **Choose G-code…** for a file you already have.

## Klipper (Moonraker) and OctoPrint
Thingforge shows these printers' status, temperatures, camera and current job, and where the printer allows it, start, pause and stop prints.

1. Open Settings › **Printers** and tap **Add Printer**, or tap **Set Up a Printer** on the Printer tab.
2. Thingforge looks for printers at once. Pick yours under **On This Network**, or tap **Enter an Address** and type its name or IP address, such as `printer.local`.
3. On the **Connection** page, give it a name and a color, and check the connector and address. For OctoPrint, tap **Request a Key from OctoPrint** and approve Thingforge in OctoPrint's web page, or paste an API key. The key stays in this device's Keychain.
4. **Test Connection** reaches the printer and fills in its build volume. Check the **Machine** and **On the Printer Now** sections: the nozzle, materials and build plate are what Thingforge checks a file against before a print.

Not in the list? See [turning on zeroconf](forge-help://zeroconf).

The first time Thingforge looks for printers, your device asks whether Thingforge may use the local network. Thingforge needs that to find and talk to your printer. If you chose Don't Allow, turn on Local Network for Thingforge in the Settings app.

## Several printers
Add as many as you like. The Printer tab's title menu picks which one it shows, or **No Printer (Export Only)**. Tap a printer in Settings › Printers to change it, or swipe to **Forget** it; Thingforge removes its settings and key, and nothing changes on the printer.

## Before every print
Starting a print always goes through **Before Printing**: the file and the printer, then checks such as Printer Ready, Heaters Off, Nozzle, Material, Bed Size and Printer Health. You tick **The bed is clear** and **Filament is loaded** yourself. Only **Start Print** starts the print.

**Emergency Stop** on the Printer tab stops the printer at once, after asking.

See also [Printer Health](forge-help://printer-doctor).
