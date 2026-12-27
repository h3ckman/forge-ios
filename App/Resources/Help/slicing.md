# Slicing
Slicing turns the plate into G-code, the file your printer runs: every layer and every move of the nozzle. Thingforge slices on this device, with no internet connection.

## Print settings
The inspector's **Print Settings** are the slicer's three profiles, as on a computer:
- **Printer Profile:** your printer's bed, height, nozzle and limits. The plate shows that bed. With a printer added in Settings, Thingforge picks its profile for you, or asks you to choose when it can't tell which one it is, and keeps your choice.
- **Process:** how it prints: layer height, walls, infill, speed. Thingforge starts with a standard 0.20 mm process.
- **Filament:** the material and its temperatures, from Settings › Printing Defaults or what's loaded in your printer.

The Process and Filament lists show only what suits the chosen printer profile. Each list is grouped by maker and has a search field.

Below them, **Layer Height**, **Infill** and **Supports** (Off, Normal or Tree) change the process for this plate. Each starts at the process's own value; **Use the Process's Settings** puts them all back.

## Slice and check
1. Arrange the plate, then tap **Slice** at the bottom (Command-R). **Cancel Slice** stops it.
2. Thingforge checks the G-code for anything the printer can't do. Printing waits until a slice passes.
3. **Preview** shows the result layer by layer. Drag the scrubber through the layers, or turn on **Moves** to follow the nozzle along the top layer. **Prepare** goes back to the plate.

Moving an object or changing a setting makes the slice out of date, and **Slice** appears again.

## Print or export
After slicing, **Print…** (or **Export…** with no printer) shows what you can do with the G-code:
- **Print** checks the printer with you, then starts the print. Nothing starts until you tap **Start Print**. [Printers](forge-help://printers).
- **Upload Only** puts the file on the printer without starting it.
- **Export G-code** shares it, or saves it to Files or an SD card. It names the printer the file was made for: don't print it on another kind.

## What a slice keeps
When the plate came from a project, each slice is saved into that project's folder with a record of the slicer, its version and the three profiles, so you can tell slices apart later.
