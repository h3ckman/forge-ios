---
paths:
  - "{App,Gallery}/Sources/**/*.swift"
  - "Extensions/**/*.{swift,xcstrings}"
  - "Packages/{ForgeUI,LiveActivityShared,ModelViewer,CaptureKit}/Sources/**/*.{swift,xcstrings}"
  - "Packages/ForgeTokens/Sources/ForgeTokens/**/*.swift"
  - "App/Resources/Strings/*.xcstrings"
---

# Thingforge on iOS: color, type, motion and accessibility

**Status:** Current ([#233](https://github.com/h3ckman/forge-ios/issues/233), [#260](https://github.com/h3ckman/forge-ios/issues/260), [#310](https://github.com/h3ckman/forge-ios/issues/310), [h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439)) · **Updated:** 2026-12-24 · **Part of:** forge D-63

Color and glass, type and symbols, motion, and accessibility: part of the UI rules, [`ui.md`](ui.md). Read its introduction first; cite these as UI-n. Each rule's examples, reasons and Apple sources are in [`reference/ui-style.md`](reference/ui-style.md), under its number.

## Color and glass

### 30. One accent
The tint (the app's AccentColor, or a chosen accent applied with `.appAppearance(_:)`, rule 53) goes on actions, selection, links and the confirm check, never on body text; system controls keep their system colors, red is only for destructive actions, kit code sets no tint of its own except `AccentFill` on a prominent button (`prominentButton(_:)` or `.tint(.accentFill)`), and small orange text below 18 points and not bold uses `accentText`. [More](reference/ui-style.md#ui-30)
**Check:** Review; the contrast check, once it exists (planned).

### 31. Roles, not values
Colors come from the system colors SwiftUI names (`.primary`, `.secondary`, `.tint`, the grouped backgrounds), the app's AccentColor and product colors straight from ForgeTokens, with no theme object: iOS does the theming. [More](reference/ui-style.md#ui-31)
**Check:** The no-literals lint, `SourceLintTests.noLiterals` in the Gallery's tests.

### 32. Product colors stay apart
Printer states, the heat scale, filament and G-code colors are Thingforge's own and never stand in for the accent, and a thing's own color, such as a filament's, carries through its flow. [More](reference/ui-style.md#ui-32)
**Check:** Review.

### 33. Glass only on the control layer
Bars, tab bars, toolbars, menus, sheets and floating controls are Liquid Glass and content, cards included, is solid (the one glass card is a print's status over its own camera); never glass on glass, shapes that sit together share one `GlassEffectContainer`, and words over a camera or a photo sit on a dark scrim capsule (`InstructionCapsule`, `OverlayCapsule`) or, wherever it stays legible, on glass, one of the two per surface. [More](reference/ui-style.md#ui-33)
**Check:** Review, over the Gallery's five backdrops; words on glass also with Reduce Transparency and Increase Contrast on.

### 34. Identity from type and art
Thingforge's character comes from type, art and our own colors, not from restyled chrome, on iOS's own background with solid cards. [More](reference/ui-style.md#ui-34)
**Check:** Review.

### 53. Appearance changes values, never structure
The accent, light or dark, and any other look a person chooses reach views as environment values set once at the root with ForgeUI's `.appAppearance(_:)`, the only place a nil tint goes; below it, views draw with semantic styles, apply `.tint(_:)` only to the view whose tint changes, and never branch between views (`if`, `switch`, `?:`) or wrap content in `AnyView` on an appearance value, so switching keeps every stack, scroll position and state. [More](reference/ui-style.md#ui-53)
**Check:** Review; in ForgeUI and the Gallery, `SourceLintTests.noAppearanceBranches` flags a modifier that branches on a tint or color scheme around its content, and `SourceLintTests.noNilTintBelowTheRoot` a `.tint(nil)` or a `?:` inside `.tint(…)` with `nil` on either side, and the repo check's `rules` check (`scripts/check.repo.sh`) in `App/`, `Extensions/` and the other UI packages the same nil tint; the Ship gate's theme switch.

### 48. Capture surfaces are dark
A camera screen's control layer is always dark (ForgeUI's `captureSurface()`), the feed is never tinted, filtered or themed, and the accent marks only what's selected or locked; everything else over the feed is white with a dark halo, or on glass. [More](reference/ui-style.md#ui-48)
**Check:** Review over a camera feed; the capture entries' snapshots in Light, where they stay dark.

## Type and symbols

### 35. Text styles only
Text uses the system text styles (`.body`, `.headline`, …) so it scales with Dynamic Type: no fixed point sizes, and numbers that change in place use tabular digits. [More](reference/ui-style.md#ui-35)
**Check:** The no-literals lint, `SourceLintTests.noLiterals` in the Gallery's tests; snapshots at `accessibility3`.

### 36. Full color for what a thing is, flat for what you do
SF Symbols by name: full-color icon tiles and multicolor symbols mark things with an identity (printers, connectors, materials, sources, settings sections), and flat one-color symbols are for actions and generic objects. [More](reference/ui-style.md#ui-36)
**Check:** Review.

### 37. Our symbols are ours
Custom symbols are drawn from scratch in Apple's custom-symbol template format, never modified from Apple's, and live in forge `design/icons/`. [More](reference/ui-style.md#ui-37)
**Check:** Review.

## Motion

### 38. Native motion first
Use iOS's own motion (glass morphing, things growing from their source, detents, bars minimizing, symbol effects, springs), custom motion only where it explains a change, and effects tied to scrolling only subtle, explaining where something is, and stopping with Reduce Motion. [More](reference/ui-style.md#ui-38)
**Check:** Review, with Replay and Slow in the Gallery.

### 39. Every motion has a Reduce Motion version
Where something would move, scale or turn, it lands at once or fades instead and decorative loops stop, exactly (rule 52: a break is a fix); information keeps updating, and nothing essential is shown only through motion. [More](reference/ui-style.md#ui-39)
**Check:** Review with Reduce Motion on; the Gallery's Motion switch.

### 40. Timing through the kit's policy
Kit pieces and patterns animate through ForgeUI's motion policy with forge's motion tokens, entries and scenes may animate directly as long as they honor Reduce Motion (which path is a note in review, never a fix), and never is an animation or a feature lost, or a glitch, a jump or a flash. [More](reference/ui-style.md#ui-40)
**Check:** Review with Reduce Motion on, and with Replay and Slow in the Gallery.

## Accessibility

### 41. Contrast
Text is at least 4.5:1 on its ground in Light and Dark (3:1 at 18 points and up and for bold text), and symbols and control borders at least 3:1. [More](reference/ui-style.md#ui-41)
**Check:** Review in Light and Dark; `SourceLintTests.noRawProminentButtons` for a prominent button without the accent's fill (rule 30), in ForgeUI and the Gallery; the contrast check and the accessibility audit, once they exist (planned).

### 42. Color is never the only cue
A state shown in color also shows in a symbol, a shape or words. [More](reference/ui-style.md#ui-42)
**Check:** Review, with the Gallery's Color vision switch (Grayscale) and the device's Color Filters ([`gallery.md`](../ui/gallery.md#tune)).

### 43. Labels and targets
Every control has a VoiceOver label and a target of at least 44 points. [More](reference/ui-style.md#ui-43)
**Check:** Review, with VoiceOver and the Accessibility Inspector; the accessibility audit, once it exists (planned).

### 44. Layouts reflow at the largest sizes
At the accessibility text sizes, rows stack and nothing clips or truncates what matters. [More](reference/ui-style.md#ui-44)
**Check:** Snapshots at `accessibility3`; the accessibility audit, once it exists (planned); in the Gallery, the largest text sizes with Busy sample data and the Long language.

### 45. Reduce Transparency and Increase Contrast
Everything stays legible with either on: the system draws both for its own controls, and our patterns follow the environment. [More](reference/ui-style.md#ui-45)
**Check:** Snapshots with Increased Contrast; review on a device with Reduce Transparency.
