# Shared components in SwiftUI

The specs (purpose, parts, behaviour, states, accessibility) live in forge `design/components/`, one file per component, so Android builds the same thing natively. The design values come from forge `design/tokens/`. This page covers how forge-ios builds them: in `Packages/ForgeUI/Sources/ForgeUI/Components/`, each with previews at every layout class (compact, compact height, medium, expanded, large) and at a large accessibility text size ([forge-ios#25](https://github.com/h3ckman/forge-ios/issues/25)).

**Unity over customisation:** use system SwiftUI controls wherever they fit (`Stepper`, `Toggle`, `ProgressView`, sheets, `.inspector`). A shared component exists only where every Forge app needs the same behaviour. Keep `ForgeUI` thin.

| Component | Spec | SwiftUI | Used in |
|---|---|---|---|
| Printer-state badge | `printer-state-badge.md` | `PrinterStateBadge(.printing, detail: Text("62 %"))` | Not yet: the Printer header (follow-up) |
| Slice summary | `slice-summary.md` | `SliceSummary(.init(printTime:filamentGrams:layers:slicer:slicerVersion:warnings:))` | Workspace inspector |
| Number entry | `number-entry.md` | `NumberEntry(Text("Nozzle"), value: $t, in: 0...300, step: 5, unit: "°C")` | Not yet: temperatures, inspector numbers (follow-ups) |
| Hold-to-confirm button | `hold-to-confirm-button.md` | `HoldToConfirmButton(Text("…"), systemImage: "…", style: .ring, role: .destructive) { … }` | Printer tab emergency stop |

## Tokens in SwiftUI
`import ForgeUI` re-exports `ForgeTokens`.
- **Numbers:** `Tokens.Spacing.l`, `Tokens.Radius.l`, and `Tokens.Size.hitTarget` go straight into `padding`, `spacing`, and frames.
- **Colors:** colors are shape styles that follow light, dark, and increased contrast, as in `.foregroundStyle(Tokens.Color.Printer.heating)`. Where an API needs a `Color`, use `Color(Tokens.Color.accent)`.
- **Type and motion:** `Font.forge(Tokens.Typography.numeric)` and `Animation.forge(duration:easing:)`.
- **Layout:** `WorkspaceLayout` reads its breakpoints from `Tokens.Layout`.
- **Regenerating:** after a token change is committed in forge, run `swift run --package-path Packages/ForgeTokens forge-tokens`.

## Adoption so far, and follow-ups
These now use tokens:
- The Printer tab: spacing, card radius and surface, background, state colors, the warning color, and the emergency stop as `HoldToConfirmButton`.
- The preflight sheet's check colors.
- Project file rows.
- The error colors in the object list and the inspector.
- The Workspace's floating inspector: width, radius, padding.
- The slice result in the inspector, as `SliceSummary`.

The follow-ups below change a look or a snapshot rather than swap an equal value, so they were left for later:
- Show the Printer tab header as a `PrinterStateBadge`. Its words are richer than the seven states, so pass them as the label.
- Make temperature targets (`TemperatureSheet`) and the printer form's build volume `NumberEntry`s.
- Draw `CanvasPlaceholder` and the plate canvas background in `color.canvas.background`, and re-record the Workspace snapshots.
- Give the G-code preview its palette from `Tokens.GCode` once the app shows `GCodePreview`. Build `GCodePreview.Palette` from `Tokens.GCode.Feature.byName` (its keys are GCodeKit's `Feature` raw values), `travel`, `Gradient.all`, `Tool.all`, and `toolMarker`.
- Bring the off-scale spacings onto the scale (6 pt in the preflight sheet, slice progress, and the printer form), and the canvas controls' 50 pt offset.
- Add snapshot tests of the components themselves, beside the Workspace's.

## Guidance: tips, assistants, help (forge D-49)
The framework is in `Packages/ForgeUI/Sources/ForgeUI/Guidance/` ([forge-ios#31](https://github.com/h3ckman/forge-ios/issues/31)). The specs are forge `design/components/tips.md` and `assistant-sheet.md`. The content format is forge `design/guidance/README.md`.

- **`Guidance`** is the app's store, in the environment as `\.guidance`. It holds:
  - the content (`GuidanceContent`: entries and help pages)
  - the signals rules read: `donate("slice.finished")`, `set("printer.configured", to: true)`, stored in `UserDefaults` on the device only
  - Settings › Show tips (`showsTips`)
  - `performAction`, the app's handler for named actions (tip buttons, "Do it for me")

  `ForgeApp` creates it, calls `Guidance.configureTips()` once at launch, and applies `.forgeTipStyle()`.
- **Tips:** every entry becomes a `GuidanceTip`. All of them share one TipKit parameter, the ids whose rules hold, so new tips need no code. TipKit still handles frequency, showing once, and dismissal. Show a tip with `GuidanceTipView("id")` inline or `.guidancePopoverTip("id")` on a control. Their buttons open help pages and assistants, or call the app.
- **`AssistantSheet(entry)`** shows a short task in steps: check, explain, Do it for me / Show me how / Skip, with progress and a summary at the end.
- **Help:** `HelpView(page)` renders a Markdown page (headings, paragraphs, lists, inline styles, `forge-help://topic` links). `HelpLibraryView(pages)` lists the pages with search. It's in Settings › Help.
- **Samples:** a sample tip and a sample assistant exist only in previews (`GuidancePreviews.swift`) and in the tests' fixtures, which match forge's `design/guidance/examples/`.

Next, with the first real entries:
- Bring forge `design/guidance/` into the app bundle as a `Guidance` folder, checked against forge in CI like the tokens.
- Add help pages to Spotlight and the Search tab.
- Build the user paths: forge-ios#27, D-45, D-48.
