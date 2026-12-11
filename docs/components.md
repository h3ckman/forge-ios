# Shared components

The components every Forge app has, written as a spec: name, parts, behaviour, states, where it's used. Each platform builds them natively (a SwiftUI view here, a Compose function on Android) from the same tokens (`design/tokens/`), so they look and behave the same without sharing UI code (forge `docs/ui-design.md`, "Design system: unique but unified"; D-29). Words come from the String Catalog.

The SwiftUI versions live in `Packages/ForgeUI/Sources/ForgeUI/Components/`, each with previews at every layout class (compact, compact height, medium, expanded, large) and at a large accessibility text size. Status: built [forge-ios#25](https://github.com/h3ckman/forge-ios/issues/25).

## Tokens in code
- **SwiftUI** (`ForgeUI`, which re-exports `ForgeTokens`): `Tokens.Spacing.l`, `Tokens.Radius.l`, `Tokens.Size.hitTarget` are numbers and go straight into `padding`, `spacing`, and frames. Colors are shape styles that follow light, dark, and increased contrast: `.foregroundStyle(Tokens.Color.Printer.heating)`; `Color(Tokens.Color.accent)` where an API needs a `Color`. `Font.forge(Tokens.Typography.numeric)` and `Animation.forge(duration:easing:)` map type and motion. `WorkspaceLayout` reads its breakpoints from `Tokens.Layout`.
- **Compose and CSS:** generated from the same JSON when those apps start.

## Inventory

### Printer-state badge
- **Name:** `PrinterStateBadge` (iOS); `PrinterStateBadge` composable on Android.
- **Parts:** a symbol, the state's word, an optional detail (progress, a temperature); a capsule tinted with the state's color at 15 % behind them.
- **States and tokens:** offline (`color.printer.offline`, wifi-slash symbol, "Not connected") · idle ("Ready", `printer.idle`) · heating (flame, pulses unless Reduce Motion, `printer.heating`) · printing (layers, `printer.printing`) · paused (`printer.paused`) · error (warning triangle, `printer.error` = `status.critical`) · done (checkered flag, "Finished", `printer.done` = `status.success`).
- **Behaviour:** color is never the only cue: every state has its own symbol and word. A screen that knows more may replace the word ("Halted", "Starting up") but keeps the state's color and symbol. Read as one element by screen readers.
- **Type:** callout, semibold; detail in tabular figures. Padding `spacing.s` × `spacing.xs`, gap `spacing.xs`.
- **Used in:** Printer tab header, printer list rows, widgets and the Live Activity (later). Not yet adopted: the Printer tab still shows its dot and title (follow-up below).

### Slice summary
- **Name:** `SliceSummary`.
- **Parts:** figures, each a value (numeric role) over a label (caption): print time, filament (grams when the density is known, meters otherwise), layers; then the slicer and version that made the result ("OrcaSlicer 2.5.3", caption, secondary text); then the engine's warnings, each with a warning symbol in `status.warning`.
- **Behaviour:** figures sit in a row with `spacing.xl` between them and stack when the row doesn't fit (narrow inspector, large text). Every result names its slicer (D-27). Each figure is one screen-reader element, its time spoken in full words ("1 hour, 52 minutes").
- **States:** with or without filament weight, layers, and warnings. A result older than the plate is marked by its container ("The plate changed since this slice"), not by the component.
- **Used in:** the Workspace inspector after a slice (adopted); Compare's difference table (later).

### Number entry
- **Name:** `NumberEntry`.
- **Parts:** a title; a − button, a number field with its unit, a + button. Buttons are `size.hitTarget` circles on `color.surfaceSecondary` with accent symbols; the field is a `radius.m` well, numeric type.
- **Behaviour:** type a value, or step it by `step`; holding a button repeats. Values stay inside the range and are rounded to the digits shown (fraction digits are part of the spec: 0 for temperatures, 2 for layer heights). A button is disabled at its end of the range. The keyboard is numeric. Screen readers announce title, value, and unit and adjust it with the increment and decrement gestures; the buttons are labelled Increase and Decrease.
- **Layout:** title on the left, controls on the right; at accessibility text sizes the title goes above the controls.
- **Used in:** next in temperature targets on the Printer tab and numeric settings in the inspector (follow-ups below).

### Hold-to-confirm button
- **Name:** `HoldToConfirmButton`.
- **Parts and looks:** *bar*: a capsule with a symbol and title, tint at 15 % behind; while held, a solid tint fills from the leading edge and the text turns `color.onAccent` under it. *ring*: a symbol with a ring that closes while held, for toolbars.
- **Behaviour:** acts only after a hold of `motion.duration.holdToConfirm` (1 s); letting go early cancels and the fill returns in `motion.duration.quick`. A heavy haptic marks the moment it acts. The fill is feedback, not decoration, so it stays with Reduce Motion. Screen readers get a named action with the button's title (a deliberate choice, like the hold) and a hint saying to press and hold.
- **States:** idle, holding (fill 0→1), fired, disabled (40 % opacity, no gesture or action). Role: destructive tints with `status.critical`, otherwise `accent`.
- **Rules:** only for actions that can't be undone. The emergency stop uses it (ring), only where the stop is immediate (`EmergencyStopping`), never in widgets or the Live Activity (D-17, D-39).
- **Used in:** the Printer tab's emergency stop (adopted).

## Adoption and follow-ups
Moved to tokens: the Printer tab (spacing, card radius and surface, the background, state colors, warning color, the emergency stop as `HoldToConfirmButton`), the preflight sheet's check colors, project file rows, the object list and inspector's error colors, the Workspace's floating inspector (width, radius, padding), and the slice result in the inspector as `SliceSummary`.

Left for follow-ups, because they change a look or a snapshot rather than swapping an equal value:
- The Printer tab header as a `PrinterStateBadge` (its words are richer than the seven states; pass them as the label).
- Temperature targets (`TemperatureSheet`) and the printer form's build volume as `NumberEntry`.
- `CanvasPlaceholder` and the plate canvas background on `color.canvas.background` (re-record the Workspace snapshots).
- The G-code preview's palette from `Tokens.GCode` once the app shows `GCodePreview`: build `GCodePreview.Palette` from `Tokens.GCode.Feature.byName` (keys are GCodeKit's `Feature` raw values), `travel`, `Gradient.all`, `Tool.all`, `toolMarker`.
- Off-scale spacings (6 pt in the preflight sheet, slice progress, and the printer form) and the canvas controls' 50 pt offset.
- Snapshot tests of the components themselves, beside the Workspace's.
