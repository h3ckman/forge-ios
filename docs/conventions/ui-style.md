---
paths:
  - "App/Sources/**"
  - "Gallery/Sources/**"
  - "Extensions/**"
  - "Packages/ForgeUI/Sources/**"
  - "Packages/LiveActivityShared/Sources/**"
  - "Packages/{ModelViewer,CaptureKit}/Sources/**"
  - "Packages/ForgeTokens/Sources/ForgeTokens/**"
---

# Thingforge on iOS: color, type, motion and accessibility

**Status:** Current ([#233](https://github.com/h3ckman/forge-ios/issues/233), [#260](https://github.com/h3ckman/forge-ios/issues/260), [#310](https://github.com/h3ckman/forge-ios/issues/310)) · **Updated:** 2026-12-17 · **Part of:** forge D-63

Color and glass, type and symbols, motion, and accessibility: part of the UI rules, [`ui.md`](ui.md). Read its introduction first; cite these as UI-n.

## Color and glass

### 30. One accent
The tint goes on actions, selection, links and the confirm check, never on body text. System controls keep their system colors: with the app's own accent toggles stay green, and red is only for destructive actions. The tint is the app's AccentColor from its asset catalog, which leaves switches green. When a person chooses another accent, the app applies it with `.appAppearance(_:)` (rule 53) and switches take it too, as Apple documents: `.tint(_:)` is how SwiftUI tints a switch, in place of `SwitchToggleStyle(tint:)`, which is deprecated for it ([SwitchToggleStyle init(tint:)](https://developer.apple.com/documentation/swiftui/switchtogglestyle/init(tint:)), [tint(_:)](https://developer.apple.com/documentation/swiftui/view/tint(_:))). Keeping them green under a chosen accent would take a branch or a tint on each toggle, which rule 53 rules out. Kit code never sets a tint of its own, except the accent's fill on a prominent button: a filled button, badge or chip takes the `AccentFill` color set (forge's `color.accentFill`), through ForgeUI's `prominentButton(_:)` or `.tint(.accentFill)` on that control only, so its white label keeps its contrast in Dark and with Increase Contrast, where the accent stays light for tinted text; it follows a chosen accent as the tint does. Small orange text, below 18 points and not bold, uses `accentText`. ([HIG: Color](https://developer.apple.com/design/human-interface-guidelines/color), [Toggles](https://developer.apple.com/design/human-interface-guidelines/toggles))
**Check:** Review; the contrast check, once it exists (planned).

### 31. Roles, not values
Colors come from the system colors SwiftUI names (`.primary`, `.secondary`, `.tint`, the grouped backgrounds), the app's AccentColor from its asset catalog (forge's `color.accent`), and product colors straight from ForgeTokens (printer and job states, chart series, `HeatScale`). There's no theme object: iOS does the theming. The Gallery's System theme comparison stays in the Gallery. ([HIG: Color](https://developer.apple.com/design/human-interface-guidelines/color))
**Check:** The no-literals lint, `SourceLintTests.noLiterals` in the Gallery's tests.

### 32. Product colors stay apart
Printer states, the heat scale, filament and G-code colors are Thingforge's own, and never stand in for the accent. A thing's own color, such as a filament's, carries through its flow. ([HIG: Color](https://developer.apple.com/design/human-interface-guidelines/color))
**Check:** Review.

### 33. Glass only on the control layer
Bars, tab bars, toolbars, menus, sheets and floating controls are Liquid Glass, and iOS gives them glass on its own. Content, including cards, is solid; content over a picture uses a standard material with hierarchical text. Over media, glass sits on the controls, and clear glass goes only over rich media, with a dimming layer when it's bright. Words over a camera or a photo (a hint, coaching, a readout) sit on a dark scrim capsule by default, ForgeUI's `InstructionCapsule` or `OverlayCapsule`, which reads over any picture, as Camera's zoom stops sit in dark circles. Glass is the richer option for those words wherever it stays legible: over the Gallery's five backdrops, with Reduce Transparency and Increase Contrast on, and with hierarchical text. A surface keeps one of the two for all its words. Glass shapes that sit together share one `GlassEffectContainer`; never glass on glass, and glass is tinted with its own tint, never a fill inside it. The one glass card is a print's status over its own camera, where the picture is the page (ForgeUI's `.groupBoxStyle(.glass(_:))`, taking Apple's `Glass`). iOS's glass adapts to Reduce Transparency and Increase Contrast by itself ([HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials), [Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views)).
**Check:** Review, over the Gallery's five backdrops; words on glass also with Reduce Transparency and Increase Contrast on.

### 34. Identity from type and art
Thingforge's character comes from type, art and our own colors, not from restyled chrome: our own rule. The ground is iOS's own background, true black in Dark and lifting in sheets and popovers ([HIG: Dark Mode](https://developer.apple.com/design/human-interface-guidelines/dark-mode)), and cards are solid.
**Check:** Review.

### 53. Appearance changes values, never structure
The accent, light or dark, and any other look a person chooses reach views as environment values set once at the root, with ForgeUI's `.appAppearance(_:)`: an optional `.tint` and an optional `.preferredColorScheme` (nil is the app's AccentColor and the device's setting), plus the window's tint and style for what UIKit draws. Only the root passes a nil tint, where it leaves the app's AccentColor. Below it, a nil tint doesn't mean "the tint around me": it clears every `.tint` above it, so the view draws as if none were set, with text and links in the window's tint and switches, spinners and bordered fills in their system colors. So below the root, leave `.tint(_:)` off and apply it only to the view whose tint changes. Adding a tint isn't neutral either: any `.tint`, including `@Environment(\.tintColor)` and the color already in use, turns switches and a bordered button's fill to it, where the window's tint alone leaves them in their system colors. What a nil tint and an added tint do is what SwiftUI draws, which Apple's docs don't spell out (the nil-tint probe, [#301](https://github.com/h3ckman/forge-ios/issues/301)). Switching keeps every stack, scroll position and state. The mechanism is Apple's ([tint(_:)](https://developer.apple.com/documentation/swiftui/view/tint(_:)), [preferredColorScheme(_:)](https://developer.apple.com/documentation/swiftui/view/preferredcolorscheme(_:))); offering the choice is ours.
- **Views draw with semantic styles:** `.tint`, `.primary` and `.secondary`, the backgrounds, materials, and ForgeTokens' product colors. A view that needs the accent as a `Color` (a chart series, a gradient, a UIKit bridge) reads `@Environment(\.tintColor)`, which always holds a concrete color (the chosen accent, or `Color.assetAccent`, the asset's AccentColor, under the app's own); never a literal color. `Color.accentColor` is the app's accent ([accentColor](https://developer.apple.com/documentation/swiftui/color/accentcolor)), drawn as the window's tint, not the `.tint` around it ([#301](https://github.com/h3ckman/forge-ios/issues/301)), so inside a part that sets only `.tint` it still draws the window's accent; use the `.tint` style there. The `.tint` style never goes into `.tint(_:)`: the tint would refer to itself (rule 30).
- **Whoever makes the change animates it** (`withAnimation`), so SwiftUI's colors crossfade; views add no animation for it. What UIKit draws may switch at once.
- **Product colors don't follow the accent** (rule 32).
- **Never:** an `if`, `switch` or `?:` between views on an appearance value, or `AnyView` around content to apply one. A branch gives the content a new identity, so switching would reset it.
**Check:** Review; in ForgeUI and the Gallery, `SourceLintTests.noAppearanceBranches` flags a modifier that branches on a tint or color scheme around its content, and `SourceLintTests.noNilTintBelowTheRoot` a `.tint(nil)` or a `?:` inside `.tint(…)` with `nil` on either side, and the repo check's `rules` check (`scripts/check.repo.sh`) in `App/`, `Extensions/` and the other UI packages the same nil tint; the Ship gate's theme switch.

### 48. Capture surfaces are dark
A camera screen's control layer is always dark (ForgeUI's `captureSurface()`), whatever the app's appearance, as Camera and Measure are. The feed is evidence and stays neutral: never tinted, filtered or themed. The accent marks only what's selected or locked (the chosen mode, a toggle that's on, a locked focus or frame, a selected reading); everything else over the feed is white with a dark halo, or on glass. Data colors stay apart (rule 32): depth uses the heat scale and warnings the status colors, and a rough reading is dashed and says ± (rule 42). The shutter and capture targets keep their size at every density, and a printer's personal color never reaches capture. Our own rule, after Camera and Measure.
**Check:** Review over a camera feed; the capture entries' snapshots in Light, where they stay dark.

## Type and symbols

### 35. Text styles only
Text uses the system text styles (`.body`, `.headline`, …), so it scales with Dynamic Type. No fixed point sizes; numbers that change in place use tabular digits. ([HIG: Typography](https://developer.apple.com/design/human-interface-guidelines/typography))
**Check:** The no-literals lint, `SourceLintTests.noLiterals` in the Gallery's tests; snapshots at `accessibility3`.

### 36. Full color for what a thing is, flat for what you do
SF Symbols by name. Full-color icon tiles and multicolor symbols mark things with an identity: printers, connectors, materials, sources, settings sections. Flat symbols in one color are for actions and generic objects: share, add, more, sort, edit, close. A screen can use both. ([HIG: SF Symbols](https://developer.apple.com/design/human-interface-guidelines/sf-symbols))
**Check:** Review.

### 37. Our symbols are ours
Custom symbols are drawn from scratch in Apple's custom-symbol template format, never modified from Apple's, and live in forge `design/icons/`. The HIG suggests starting from a similar symbol's exported template; ours start from scratch so they can ship on Android and the web too (forge D-23), which makes this our own rule ([HIG: SF Symbols](https://developer.apple.com/design/human-interface-guidelines/sf-symbols)). Our templates are v5.0 with no Draw annotations, so `.drawOn` and the draw variable mode work only on Apple's symbols.
**Check:** Review.

## Motion

### 38. Native motion first
Use iOS's own motion: glass morphing, things growing from their source (`matchedTransitionSource` with a zoom transition), detents, bars minimizing, symbol effects, springs. Custom motion only where it explains a change. Effects tied to scrolling stay subtle (`scrollTransition`, `visualEffect`), explain where something is, and stop with Reduce Motion ([HIG: Motion](https://developer.apple.com/design/human-interface-guidelines/motion)).
**Check:** Review, with Replay and Slow in the Gallery.

### 39. Every motion has a Reduce Motion version
Where something would move, scale or turn, it lands at once or fades instead; decorative loops stop. This is exact (rule 52): a break is a fix. Information keeps updating, and nothing essential is shown only through motion ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility), [Motion](https://developer.apple.com/design/human-interface-guidelines/motion)).
**Check:** Review with Reduce Motion on; the Gallery's Motion switch.

### 40. Timing through the kit's policy
Motion is mostly a look, so most of it is chosen within Apple's range (rule 52). Our own rule, except Reduce Motion, which is Apple's (rule 39).
- **The default:** kit pieces and patterns animate through ForgeUI's motion policy (`.paced(_:value:moves:)`, `motion.resolve`, `resolveMovement`, `transition`), with durations and curves from forge's motion tokens (quick, standard, slow), so the Gallery's Speed switch and Reduce Motion reach them.
- **Allowed:** entries and scenes may animate directly, with `withAnimation`, `.animation(_:value:)` and a curve, duration or spring of their own, as long as they still honor Reduce Motion. Whether an animation goes through the policy, follows the Speed switch or uses the exact token is a note in review, never a fix.
- **Never:** motion that ignores Reduce Motion (rule 39); an animation or a feature lost; a glitch, a jump or a flash.
**Check:** Review with Reduce Motion on, and with Replay and Slow in the Gallery.

## Accessibility

### 41. Contrast
Text is at least 4.5:1 on its ground in Light and Dark, and 3:1 at 18 points and up and for bold text. Symbols and control borders are at least 3:1. ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility))
**Check:** Review in Light and Dark; `SourceLintTests.noRawProminentButtons` for a prominent button without the accent's fill (rule 30), in ForgeUI and the Gallery; the contrast check and the accessibility audit, once they exist (planned).

### 42. Color is never the only cue
A state shown in color also shows in a symbol, a shape or words. ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility))
**Check:** Review, with the Gallery's Color vision switch (Grayscale) and the device's Color Filters ([`gallery.md`](../ui/gallery.md#tune)).

### 43. Labels and targets
Every control has a VoiceOver label and a target of at least 44 points. ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility))
**Check:** Review, with VoiceOver and the Accessibility Inspector; the accessibility audit, once it exists (planned).

### 44. Layouts reflow at the largest sizes
At the accessibility text sizes, rows stack and nothing clips or truncates what matters. ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility))
**Check:** Snapshots at `accessibility3`; the accessibility audit, once it exists (planned); in the Gallery, the largest text sizes with Busy sample data and the Long language.

### 45. Reduce Transparency and Increase Contrast
Everything stays legible with either on. The system draws both for its own controls; our patterns follow the environment. ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility))
**Check:** Snapshots with Increased Contrast; review on a device with Reduce Transparency.
