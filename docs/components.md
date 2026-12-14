# Shared components in SwiftUI

The specs (purpose, parts, behaviour, states, accessibility) live in forge `design/components/`, one file per component, so Android builds the same thing natively. The design values come from forge `design/tokens/`. This page covers how forge-ios builds them: in `Packages/ForgeUI/Sources/ForgeUI/Components/`, each with previews at every layout class (compact, compact height, medium, expanded, large) and at a large accessibility text size ([forge-ios#25](https://github.com/h3ckman/forge-ios/issues/25)).

**Unity over customisation:** use system SwiftUI controls wherever they fit (`Stepper`, `Toggle`, `ProgressView`, sheets, `.inspector`). A shared component exists only where every Forge app needs the same behaviour. Keep `ForgeUI` thin.

| Component | Spec | SwiftUI | Used in |
|---|---|---|---|
| Printer-state badge | `printer-state-badge.md` | `PrinterStateBadge(.printing, detail: Text("62 %"))` | Not yet: the Printer header (follow-up) |
| Slice summary | `slice-summary.md` | `SliceSummary(.init(printTime:filamentGrams:layers:slicer:slicerVersion:warnings:))` | Workspace inspector |
| Number entry | `number-entry.md` | `NumberEntry(Text("Nozzle"), value: $t, in: 0...300, step: 5, unit: "°C")` | Not yet: temperatures, inspector numbers (follow-ups) |
| Hold-to-confirm button | `hold-to-confirm-button.md` | `HoldToConfirmButton(Text("…"), systemImage: "…", style: .ring, role: .destructive) { … }` | Printer tab emergency stop |
| Buttons by role | `buttons.md` | `.actionButton(.primary)` or `.secondary` on any `Button`, `Menu`, `NavigationLink` or `ShareLink`; other actions take no style | Every bordered button in the app |
| Empty state | `empty-state.md` | `ContentUnavailableView` with one `.actionButton(.primary)` and plain buttons | Every empty screen and pane |

**Buttons:** never `.buttonStyle(.bordered)`, `.borderedProminent` or `.controlSize` on a button in the app's screens: use `actionButton(_:)`, which sets both: every bordered button is `.small`, the size `ContentUnavailableView` gives its actions, set on the button because pages would otherwise draw it regular. The exceptions in `buttons.md` (walkthrough sheets, Liquid Glass over the camera, toolbars) keep the system styles directly. Tips: every tip is a guides tip (`GuideTipView`, `guidePopoverTip`) drawn by `CompactTipViewStyle`; no screen sets its own `tipViewStyle`.

## Tokens in SwiftUI
`import ForgeUI` re-exports `ForgeTokens`.
- **Numbers:** `Tokens.Spacing.l`, `Tokens.Radius.l`, and `Tokens.Size.hitTarget` go straight into `padding`, `spacing`, and frames.
- **Colors:** colors are shape styles that follow light, dark, and increased contrast, as in `.foregroundStyle(Tokens.Color.Printer.heating)`. Where an API needs a `Color`, use `Color(Tokens.Color.accent)`. Small text in the accent uses `Tokens.Color.accentText` (darker on light, 5.2:1 on white; the same as the accent otherwise); symbols, fills and large text keep `accent`. `Tokens.Brand` (bronze, steel, the ember line, the temperature scale) is for later features; no screen uses it yet.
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

## App guides: tips, walkthroughs, help (forge D-49)
The framework is in `Packages/ForgeUI/Sources/ForgeUI/AppGuides/` ([forge-ios#31](https://github.com/h3ckman/forge-ios/issues/31)); the overlay, the welcome and the first tips are [forge-ios#45](https://github.com/h3ckman/forge-ios/issues/45). The specs are forge `design/components/tips.md`, `walkthrough-sheet.md` and `app-guides-overlay.md`; the content format is forge `design/app-guides/README.md`. "Assistant" means AI (D-51); people see only "tips", "help" and the walkthroughs' own titles.

- **Content:** forge `design/app-guides/` is copied into `Packages/ForgeUI/Sources/ForgeUI/Content/AppGuides` by `Packages/ForgeUI/sync-app-guides.py`, which also writes every text into ForgeUI's String Catalog under its `guides.<entry id>.…` key with the English default. `Content/SOURCE` names the forge commit; CI's *App guides match forge* job runs `sync-app-guides.py --check` against forge at that commit. `GuideContent.bundled()` reads the copy; `GuideText.resolved()` reads ForgeUI's catalog. Help pages stay Markdown files.
- **`AppGuides`** is the app's store, in the environment as `\.appGuides`. It holds:
  - the content (`GuideContent`: entries and help pages)
  - the signals rules read: `donate("slice.finished")`, `set("printer.configured", to: true)`, stored in `UserDefaults` on the device only
  - Settings › Show tips (`showsTips`), also the content's `guides.showTips` and `guides.hideTips` actions
  - `performAction`, the app's handler for named actions, and `destination`, the app's screens for a walkthrough choice's `opens`

  `ForgeApp` creates it, calls `AppGuides.configureTips()` once at launch and `ForgeGuides.install` (`App/Sources/AppGuides/ForgeGuides.swift`: the app's actions, screens and facts), and applies `.forgeTipStyle()`.
- **Tips:** every entry becomes a `GuideTip`. All of them share one TipKit parameter, the ids whose rules hold, so new tips need no code. TipKit still handles frequency, showing once, and dismissal. Show a tip with `GuideTipView("id")` inline or `.guidePopoverTip("id")` on a control. Their buttons open help pages and walkthroughs, or call the app.
- **Overlay:** `.guideSpotlight("id")` marks a control; `.guideSpotlightHost(paused:)` on the container draws the scrim (`color.scrim` over a light blur; dim only with Reduce Transparency) with a feathered opening on the live control, an accent ring that breathes once (still with Reduce Motion), and a glass callout with a pointer beside it, arriving with a light haptic. One per visit, none while paused; tapping the scrim or Close ends the tip, and so does using the control. VoiceOver focus moves to the callout; escape closes it.
- **`WalkthroughSheet(entry)`** shows a short task in steps. A step does one of three things: check and do (Do it for me / Show me how / Skip), ask with **choices** (each runs an app action or opens an app screen; `choiceFact` records the pick, so a reopened walkthrough shows the current setting), or explain and move on (`next`). A `hero` first step fills the screen with the walkthrough's mark, a large title, a badge line, and a big primary button over `finishEarly`. Steps and choices with a `when` rule show only while it holds: the seam for a step whose feature isn't there yet. `outro` sits above the summary.
- **Help:** `HelpView(page)` renders a Markdown page (headings, paragraphs, lists, inline styles, `forge-help://topic` links). `HelpLibraryView(pages)` lists the pages with search. Settings › Help has them, Show tips, and the welcome.
- **Samples:** a sample tip and a sample walkthrough exist only in previews (`AppGuidesPreviews.swift`) and in the tests' fixtures, which match forge's `design/app-guides/examples/`.

### The first user paths
- **First-launch welcome** (`welcome`): one screen, once (`welcomeOnFirstLaunch`; plan [`plans/done/first-launch.md`](plans/done/first-launch.md), [#196](https://github.com/h3ckman/forge-ios/issues/196)). `WalkthroughSheet`'s hero with the app's icon (`AppMark` in `App/Sources/Assets.xcassets`), "Welcome to Thingforge", three rows (Discover, Create, Slice and print), the privacy line with Learn more, and Continue. `welcomeSheet` presents it full screen at compact width and as a form sheet at regular width; only its button closes it, and closing sets `welcome.seen`. It asks nothing (forge D-49, 2026-12-13): AI is offered the first time Create would use it (`localModelPrompt`), the printer from the Printer tab's empty state, tips stay on until Settings › Help › Show tips; nothing about storage (D-12 rev 6) and no permission. Settings › Help reopens it, with Done for its button.
- **Tour:** `tour.start` (Discover), `tour.projects` (Library), `tour.printer`, after the welcome.
- **Printer:** `printer.exportOnly` on the export-only tab; no tip when discovery finds nothing: Add a printer's own *No printers found* section explains zeroconf every time, with Moonraker's docs and the help page (#27); `printer.health` in the health card the first time it finds something.
- **Create:** `create.modes` and `create.aiControl` as spotlights (the second on a later visit), one `create.mode.<mode>` inline after the first mode change.
- **Workspace:** `workspace.gestures` over the plate, `workspace.firstSlice` in the inspector after the first slice.

Next:
- Forge's mark in the hero (a flame symbol stands in), walkthroughs that step across real screens with the overlay, steps that wait for the real action.
- Model-site links in the welcome once a feature uses them, as a step with a `when` rule.
- Help pages in Spotlight and the Search tab; the printer setup walkthrough (D-48).
