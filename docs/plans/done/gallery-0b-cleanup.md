# Plan: 0b cleanup, one way to extend native controls ([h3ckman/forge-ios#234](https://github.com/h3ckman/forge-ios/issues/234))

**Status:** done (2026-12-15) · **Updated:** 2026-12-15 · **Part of:** forge's polish pass, [Phase 0](https://github.com/h3ckman/forge/blob/main/docs/plans/done/ui-overhaul/00-phase-0.md) 0b; before the scenes, so they're built on the final kit

**Outcome:** landed in h3ckman/forge-ios#239. Every style in ForgeUI is a native control's style in `Kit/Styles/` with a short form and an entry, or private to its component; rule 49 and `components.md` describe the pattern; the Gallery's cards are `GroupBox`es in the surface style. The names in the table and the HUD toggle wait for Alex at checkpoint 0b. Tests run with the checkpoint, on #239.

**Goal:** one clear, Apple-shaped way to restyle iOS's own controls, used everywhere in the kit, so the Gallery shows a single pattern and the scenes build on it.

**Why:**
- Seven sessions extended native controls in parallel (Alex, 2026-12-15: extend native before building custom). The approach is right: each piece stays iOS's own control (`Button`, `Toggle`, `Gauge`, `ProgressView`, `Label`, `GroupBox`, `ControlGroup`, `DisclosureGroup`, `LabeledContent`) and only its look changes through Apple's style protocols, so roles, states, keyboard, pointer and accessibility come from iOS.
- But each session did it alone. The branch has 35 custom styles in 18 files:
  - **Copies:** five capsule label styles, three ring styles and three card group-box styles that differ only in fill or spacing.
  - **Names:** they don't follow Apple's `<What><Kind>Style` (`BorderedButtonStyle`, `SwitchToggleStyle`).
  - **Exposure:** only 8 have Apple's short form (`.labelStyle(.coaching)`), and many are `internal`, so the app can't use them.
  - **Two answers to one question:** a custom `HUDToggleStyle` beside iOS's own `.toggleStyle(.button)` with `.buttonStyle(.glass)`.
  - **Accessibility:** each custom toggle style wires it by hand, differently.
  - Plus 76 hand-drawn card surfaces in the Gallery, about 90 opacity literals in ForgeUI, and spacing tokens used as line widths.

## The pattern
This becomes rule 49 in [`ui-rules.md`](../../conventions/ui.md) and a section in [`components.md`](../../ui/components.md).

1. **Extend first.** When a control needs another look or behavior, write a style for iOS's own control (`ButtonStyle`, `PrimitiveButtonStyle`, `ToggleStyle`, `LabelStyle`, `GaugeStyle`, `ProgressViewStyle`, `GroupBoxStyle`, `LabeledContentStyle`, `ControlGroupStyle`, `DisclosureGroupStyle`, `TipViewStyle`) or use its modifiers. Build a control from scratch only when neither can do it, and say why in its doc comment. `CompactTipViewStyle` is the model.
2. **Name it like Apple:** `<What><Kind>Style`, such as `ShutterButtonStyle`, `ChipToggleStyle` or `RingGaugeStyle`. Give it a short form in an `extension <Kind>Style where Self == …`: `.buttonStyle(.shutter)`, `.toggleStyle(.chip)`, `.gaugeStyle(.ring)`.
3. **Public or private:**
   - A style screens use is `public` and lives in ForgeUI `Kit/Styles/`, one file per kind (`ButtonStyles.swift`, `LabelStyles.swift`…). It has a Gallery entry.
   - A style that's only how one component draws itself is `private`, next to that component.
4. **One style per look.** Variation goes in parameters (`.capsule(.glass)`, `.capsule(.tinted(color))`), not in new types.
5. **Accessibility stays iOS's.** A style keeps `configuration`'s label and role. A custom `ToggleStyle` built on a `Button` applies the kit's one helper, so VoiceOver hears a toggle with its state, the same way everywhere.
6. **Tokens:** spacing tokens are for spacing. Stroke widths and recurring tints and scrims are named in one place in `Kit/Styles/`, not scattered literals.

## Every style, and what happens to it
| Style today | Where | Becomes |
|---|---|---|
| `OverlayCapsuleLabelStyle` (solid dark) | GlassAndMedia | **`CapsuleLabelStyle`**, public, `.labelStyle(.capsule(.scrim))` |
| `CaptureBadgeLabelStyle` (glass, tone) | Capture | `.labelStyle(.capsule(.glass, tone:))` |
| `CoachingLabelStyle` (glass, larger) | Capture | `.labelStyle(.capsule(.glass, tone:, size: .large))` |
| `BadgeLabelStyle` (tinted fill) | PrinterStateBadge | `.labelStyle(.capsule(.tinted(color)))` |
| `RowChipLabelStyle`, `MarkLabelStyle` (quiet fill) | RichRows, PreviewCard | `.labelStyle(.capsule(.quiet, size: .small))` |
| `RingProgressViewStyle` | RowsAndStatus | **`RingProgressViewStyle`**, public, `.progressViewStyle(.ring)`, drawn by one shared ring |
| `CaptureRingProgressStyle` | Capture | `.progressViewStyle(.ring(track: false))` |
| `CaptureRingGaugeStyle` | Capture | **`RingGaugeStyle`**, public, `.gaugeStyle(.ring)`, the same ring |
| `CoverageGaugeStyle`, `CaptureLevelGaugeStyle` | Capture | public, renamed `CoverageGaugeStyle` (kept) and `LevelGaugeStyle`, with short forms |
| `SurfaceGroupBoxStyle` (Gallery), `TileGroupBoxStyle`, `IntroCardGroupBoxStyle` | Symbols, Metrics, IntroCard | **`SurfaceGroupBoxStyle`**, public in ForgeUI, `.groupBoxStyle(.surface)` |
| `CaptureShutterStyle` | Capture | `ShutterButtonStyle`, `.buttonStyle(.shutter)` |
| `CaptureSeriesShutterStyle` | Capture | `HoldShutterButtonStyle`, `.buttonStyle(.holdShutter)` |
| `IdentityTileStyle` | Identity | `TileButtonStyle`, `.buttonStyle(.tile(selected:))`; also the picture cards Tune's complexion picker draws by hand |
| `IdentitySwatchStyle`, `IdentityGlyphStyle` | Identity | `SwatchButtonStyle`, `GlyphButtonStyle`, public, for any curated color or symbol grid (filaments too) |
| `LinkRowButtonStyle` | WhatsNewSheet | public, `.buttonStyle(.linkRow)` |
| `ChipToggleStyle` | HorizontalMenu | public, `.toggleStyle(.chip)` (filter chips anywhere) |
| `HUDToggleStyle` | GlassAndMedia | kept only if iOS's `.toggleStyle(.button)` with `.buttonStyle(.glass)` doesn't show its on state clearly over a dark picture (checked in the Simulator) |
| `ChoiceCardToggleStyle`, `ChoiceLabelStyle` | ChoiceList | private to ChoiceList |
| `StepsProgressViewStyle` | WelcomePager | public, `.progressViewStyle(.steps)` (setup wizards too) |
| `MetricChipStyle`, `SnippetMetricStyle` | Metrics, SnippetCards | one **`MetricLabeledContentStyle`**, public, `.labeledContentStyle(.metric)`, if the two are the same look; otherwise two |
| `CompactLabelStyle` | Metrics | iOS's own `.labelIconToTitleSpacing(_:)`, no style |
| `HitTargetIconLabelStyle` | CanvasControls | private |
| `SymbolCaptionLabelStyle`, `FeatureLabelStyle`, `SnippetLabelStyle` | Symbols, WhatsNewSheet, SnippetCards | `.symbolCaption` stays public; `FeatureLabelStyle` public (`.labelStyle(.feature)`, used by What's New and guides); `SnippetLabelStyle` private |
| `GlassControlGroupStyle` | CanvasControls | public, `.controlGroupStyle(.glass)` |
| `CaptureDisclosureStyle` | Capture | `GlassDisclosureGroupStyle`, `.disclosureGroupStyle(.glass)` |
| `CompactTipViewStyle` | Components | add `.tipViewStyle(.compact)` beside `forgeTipStyle()` |

Each component keeps its public API; only the styles' own names change. The capture and glass entries' `builtFrom` and snippets are updated to the new names.

## Steps
1. **Kit/Styles:** create ForgeUI `Kit/Styles/`, one file per kind, and move the shared styles there with their short forms, as in the table.
2. **Merge the copies:**
   - capsule labels into `CapsuleLabelStyle`;
   - the rings into one drawing with `RingProgressViewStyle` and `RingGaugeStyle`;
   - card surfaces into `SurfaceGroupBoxStyle`;
   - the two metric styles, if they're one look.

   Point every caller at the result.
3. **Names and exposure:** rename to `<What><Kind>Style`, make shared styles public with short forms, and make the rest private.
4. **Accessibility:** one `toggleTraits(isOn:)` helper for custom toggle styles (chip, choice card, HUD), used by all three.
5. **Tokens:** a small `StyleMetrics` (stroke widths, the tint wash, the scrim) in `Kit/Styles/`. Spacing tokens stop standing in for widths, and the opacities the styles repeat get names. One-off opacities inside drawings stay where they are.
6. **The Gallery's own surfaces:**
   - The 76 hand-drawn cards (`.background(Backdrop.groupedSurface, in: .rect(cornerRadius: …))`) on Foundations, entry stages and Scenes become `GroupBox` with `.groupBoxStyle(.surface)`, where they're cards.
   - The complexion picker uses `.buttonStyle(.tile(selected:))`.
7. **Entries:** one entry per style family under Components, with each style as a variant, live:
   - Capsule Labels;
   - Rings;
   - Surface;
   - Button Styles (shutter, tile, swatch, glyph, link row);
   - Toggle Styles (chip, HUD or the native glass toggle);
   - Steps Progress;
   - Metric Values.

   Each cites rule 49.
8. **Clean up:** the four Swift 6 concurrency warnings, `docs/components.md` and `docs/gallery.md` (the docs check flags both), and rule 49.
9. **Check in the Simulator:** the pieces the sessions couldn't see.
   - **Toggles:** HUD toggle against iOS's glass toggle; VoiceOver on the chip, choice card and HUD toggles.
   - **Glass:** whether `.buttonStyle(.glass)` buttons morph with `glassEffectID`; the glass palette and zoom stops over the dark camera picture.
   - **Symbols:** `checkmark.circle` drawing on, and the pulse, breathe, wiggle and rotate effects.
   - **Layout:** the palette picker's row width on a compact iPhone, and the App Icon rows.
   - **Settings:** App Icon switching.

   Record what's seen in the 0b report.
10. **Build, test and push:** the Gallery and app builds, ForgeUI and ForgeTokens tests, the registry tests, then push `feat/gallery-0b`.

## Not in this plan
The ten scenes (next, on the cleaned-up kit), the snapshot matrix, and the checkpoint 0b report.

## Decisions for Alex
1. The names in the table, or other names you prefer.
2. HUD toggles: iOS's own glass toggle if it reads well over the camera (recommended), or keep `HUDToggleStyle`.
3. The Gallery's 76 hand-drawn surfaces: sweep them now (recommended, so the Gallery uses its own kit), or after 0b.

## How we'll know it's done
- Every style in ForgeUI follows the pattern: a native control's style, named `<What><Kind>Style`, either public in `Kit/Styles/` with a short form and an entry, or private to its component.
- No two styles draw the same look.
- The Gallery builds with no warnings; the tests pass; rule 49 and `components.md` describe the pattern.
- The Simulator checks above are done, and what they showed is written down.

## What the Simulator showed (2026-12-15, iPhone, iOS 27)
- **HUD toggle against iOS's glass toggle** (`kit.hud-toggle`, Side by Side): over the camera picture both read clearly, on and off; iOS's `.toggleStyle(.button)` with `.buttonStyle(.glass)` looks all but the same as `HUDToggleStyle`. That supports the recommended answer to decision 2.
- **VoiceOver on the custom toggles:** not run (the Simulator has no VoiceOver). In code, the chip (as a filter), the choice card (as a toggle) and the HUD toggle all use `toggleTraits(isOn:)`, so VoiceOver hears a toggle and its state; a device check is still to do.
- **Glass morphing:** `.buttonStyle(.glass)` and `.glassProminent` buttons with `glassEffectID` do morph (`native.glass-morphing`, One action becomes three): Continue stretches into Start Capturing, which splits into Review, Flip and Finish joined by liquid bridges.
- **Symbols:** pulse, variable color, scale, replace, and draw on and off play on Foundations › Symbols beside their Reduce Motion versions. Breathe, wiggle and rotate were on screen but not caught mid-move. The page itself was wider than a 390-point iPhone (the variable-value row was seven large symbols in one `HStack`); the row now wraps.
- **Palette row on a compact iPhone:** inline, iOS draws `.pickerStyle(.palette)` as a segmented row of truncated names, and without the colors even as icons. `IdentityColorPalette` is now for menus only, where iOS draws tinted swatches; `kit.identity-pickers`' Color Palette shows it in a menu, and form rows use the grid.
- **App Icon:** Settings › App Icon switches to Dark and back to Default, with iOS's alert showing the new icon.

