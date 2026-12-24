---
paths:
  - "{App,Gallery}/Sources/**/*.swift"
  - "Extensions/**/*.swift"
  - "Packages/{ForgeUI,ModelViewer,CaptureKit,LiveActivityShared}/Sources/**/*.swift"
---

# How we style SwiftUI

**Status:** Current ([#245](https://github.com/h3ckman/forge-ios/issues/245), [#260](https://github.com/h3ckman/forge-ios/issues/260), [#310](https://github.com/h3ckman/forge-ios/issues/310), [h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439)) · **Updated:** 2026-12-24 · **Part of:** forge D-63; the research behind it is forge `docs/research/apple-tutorials.md`

Theming, glass, symbols, motion and accessibility, SWIFTUI-63–87: part of [`swiftui.md`](swiftui.md), the SwiftUI rulebook. Read its [*How to use this page*](reference/swiftui.md#how-to-use-this-page) first. Each rule's examples, reasons and Apple sources are in [`reference/swiftui-style.md`](reference/swiftui-style.md), under its number.

## Theming
Where the tint goes and that it's the `AccentColor` asset: [UI-30](ui-style.md#30-one-accent). How a person's look reaches views (`.appAppearance(_:)` once at the root, `@Environment(\.tintColor)` for the accent as a `Color`, never `.tint(nil)` below the root, a conditional such as `.tint(isOn ? .red : nil)` included, and the change inside `withAnimation`): [UI-53](ui-style.md#53-appearance-changes-values-never-structure). Product colors: [UI-32](ui-style.md#32-product-colors-stay-apart).

### 63. System colors stay dynamic
`.secondary`, the fills and the grouped backgrounds, never token copies of their values. [More](reference/swiftui-style.md#swiftui-63)
**Check:** The no-literals lint, `SourceLintTests.noLiterals`, in ForgeUI and the Gallery; Review elsewhere and for token copies.

### 64. Text over art uses hierarchical styles
Set the foreground once and use `.secondary` under it, never a hand-picked white opacity. [More](reference/swiftui-style.md#swiftui-64)
**Check:** Review: `git grep -n 'white.opacity' -- '*.swift'`.

### 65. A per-item color has the shape of Scrumdinger's `Theme`
A `String`, `CaseIterable`, `Identifiable`, `Codable` enum of color sets, each with a text color that's never named `accentColor`. [More](reference/swiftui-style.md#swiftui-65)
**Check:** Review.

## Glass and materials
Where glass goes (the control layer only, clear glass over rich media, the one glass card): [UI-33](ui-style.md#33-glass-only-on-the-control-layer).

### 66. A custom floating control uses `glassEffect`
Applied after its appearance modifiers; bars, sheets and menus get glass from iOS. [More](reference/swiftui-style.md#swiftui-66)
**Check:** Review.

### 67. Several glass shapes share one `GlassEffectContainer`
Side by side, so they blend and morph; never glass on glass: things on glass use fills and vibrancy. [More](reference/swiftui-style.md#swiftui-67)
**Check:** Review, over the Gallery's backdrops.

### 68. Variants are Apple's `Glass` values
(`.regular`, `.clear`, `.tint(_:)`, `.interactive()`), passed through, never an enum of ours; "on" is the glass's own tint. [More](reference/swiftui-style.md#swiftui-68)
**Check:** Review.

### 69. No glass fallbacks of ours
We never read Reduce Transparency or Increase Contrast to swap glass, which adapts by itself. [More](reference/swiftui-style.md#swiftui-69)
**Check:** Review: `git grep -n accessibilityReduceTransparency -- '*.swift'` near a `glassEffect`.

## Symbols
Our own symbols, drawn from scratch: [UI-37](ui-style.md#37-our-symbols-are-ours).

### 70. SF Symbols by name, effects through the motion policy
Symbol effects (`symbolEffect`) follow the kit's motion policy like any other motion. [More](reference/swiftui-style.md#swiftui-70)
**Check:** Review.

### 71. A custom symbol has a label
So VoiceOver doesn't read its asset name: `Image(_:bundle:label:)`. [More](reference/swiftui-style.md#swiftui-71)
**Check:** Review, with VoiceOver.

## Motion and haptics
What may animate directly and what's a note or a fix in review: [UI-40](ui-style.md#40-timing-through-the-kits-policy). Scroll-linked effects: [UI-38](ui-style.md#38-native-motion-first).

### 72. Kit pieces and patterns animate through the kit's policy
`.paced(_:value:moves:)` and `withAnimation(motion.resolve(…))`, not a raw `.animation(_:value:)` or a read of `accessibilityReduceMotion`. [More](reference/swiftui-style.md#swiftui-72)
**Check:** Review: `git grep -n -e '\.animation(' -e accessibilityReduceMotion -- 'Packages/ForgeUI/Sources'`.

### 73. Springs from the tokens
`Animation.forge()` is a spring, which keeps its velocity when interrupted; `.forge(duration:easing:)` for motion nothing interrupts. [More](reference/swiftui-style.md#swiftui-73)
**Check:** Review.

### 74. Say when it moves
A change that moves, scales or turns something passes `moves: true` or uses `motion.resolveMovement(…)`; fades use `.paced(_:value:)` and `motion.resolve(…)`; insertions use `motion.transition(_:)`. [More](reference/swiftui-style.md#swiftui-74)
**Check:** Review, with Reduce Motion on.

### 75. Reduce Motion lands movement at once and fades the rest
The policy does it (UI-39): movement lands at once, other changes get a quick ease-in-out, move and scale transitions become `.opacity`, and information keeps updating. [More](reference/swiftui-style.md#swiftui-75)
**Check:** Review with Reduce Motion on; the Gallery's Motion switch.

### 76. Things grow from their source
With the zoom transition, through ForgeUI's `zoomSource` and `zoomTransition`. [More](reference/swiftui-style.md#swiftui-76)
**Check:** Review.

### 77. Loops and steps are `phaseAnimator` or `keyframeAnimator`; clocks are `TimelineView`
With a loop's animation from `resolveMovement`; never a `repeatForever` toggle or a loop of `Task.sleep`. [More](reference/swiftui-style.md#swiftui-77)
**Check:** Review: `git grep -n -e repeatForever -e 'Task.sleep' -- '*.swift'`.

### 78. Haptics follow people's actions
`sensoryFeedback`, with `condition:` when a Bool trigger should play only one way, and never for something that changes while scrolling. [More](reference/swiftui-style.md#swiftui-78)
**Check:** Review.

## Accessibility
The minimums (contrast, color, labels and targets, reflow, Reduce Transparency and Increase Contrast) are [UI-41–45](ui-style.md#accessibility).

### 79. Combine label-and-value rows
`.accessibilityElement(children: .combine)`; a summarized group uses `.ignore` with its own label and value.
**Check:** Review, with VoiceOver.

### 80. Card and section titles are headers
`.accessibilityAddTraits(.isHeader)`.
**Check:** Review, with VoiceOver's headings rotor.

### 81. Every icon-only button has a label
Usually from `Label` with `.labelStyle(.iconOnly)` rather than an image alone.
**Check:** Review, with VoiceOver.

### 82. Units are spoken in words
("10 minute print"), not read as symbols.
**Check:** Review, with VoiceOver.

### 83. A slider speaks its value
A visible duplicate of it is hidden from VoiceOver.
**Check:** Review, with VoiceOver.

### 84. Items that must stay small show the large content viewer
Such as the tab bar's accessory. [More](reference/swiftui-style.md#swiftui-84)
**Check:** Review at an accessibility text size.

### 85. Every gesture on a custom control has an accessibility action
`accessibilityAction(named:)`, `accessibilityAdjustableAction` for a dial or scrubber, `accessibilityZoomAction`, and Magic Tap for the main action. [More](reference/swiftui-style.md#swiftui-85)
**Check:** Review, with VoiceOver.

### 86. A control drawn by hand reads as its native twin
With `accessibilityRepresentation`; a hand-drawn toggle adds `toggleTraits(isOn:)` (UI-49), and a selection style adds `.isSelected`. [More](reference/swiftui-style.md#swiftui-86)
**Check:** Review, with VoiceOver.

### 87. Focus and reading order follow what matters
Focus moves with `AccessibilityFocusState`, and reading order follows the layout, so side-by-side columns are a `Layout` that places items in order. [More](reference/swiftui-style.md#swiftui-87)
**Check:** Review, with VoiceOver.
