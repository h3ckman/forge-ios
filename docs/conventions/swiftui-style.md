---
paths:
  - "{App,Gallery}/Sources/**/*.swift"
  - "Extensions/**/*.swift"
  - "Packages/{ForgeUI,ModelViewer,CaptureKit,LiveActivityShared}/Sources/**/*.swift"
---

# How we style SwiftUI

**Status:** Current ([#245](https://github.com/h3ckman/forge-ios/issues/245), [#260](https://github.com/h3ckman/forge-ios/issues/260), [#310](https://github.com/h3ckman/forge-ios/issues/310)) · **Updated:** 2026-12-17 · **Part of:** forge D-63; the research behind it is forge `docs/research/apple-tutorials.md`

Theming, glass, symbols, motion and accessibility, SWIFTUI-63–87: part of [`swiftui.md`](swiftui.md), the SwiftUI rulebook. Read its *How to use this page* first.

## Theming
Where the tint goes and that it's the `AccentColor` asset: [UI-30](ui-style.md#30-one-accent). How a person's look reaches views (`.appAppearance(_:)` once at the root, `@Environment(\.tintColor)` for the accent as a `Color`, never `.tint(nil)` below the root, a conditional such as `.tint(isOn ? .red : nil)` included, and the change inside `withAnimation`): [UI-53](ui-style.md#53-appearance-changes-values-never-structure). Product colors: [UI-32](ui-style.md#32-product-colors-stay-apart).

### 63. System colors stay dynamic
`.secondary`, the fills and the grouped backgrounds, never token copies of their values, which don't lift in sheets and popovers. ([HIG: Color](https://developer.apple.com/design/human-interface-guidelines/color), [HIG: Dark Mode](https://developer.apple.com/design/human-interface-guidelines/dark-mode))
**Check:** The no-literals lint, `SourceLintTests.noLiterals`, in ForgeUI and the Gallery; Review elsewhere and for token copies.

### 64. Text over art uses hierarchical styles
Set the foreground once and use `.secondary` under it, never a hand-picked white opacity. ([HierarchicalShapeStyle.secondary](https://developer.apple.com/documentation/swiftui/hierarchicalshapestyle/secondary))
**Check:** Review: `git grep -n 'white.opacity' -- '*.swift'`.

### 65. A per-item color has the shape of Scrumdinger's `Theme`
A `String`, `CaseIterable`, `Identifiable`, `Codable` enum naming color sets, each with a color for text on it. Ours is `IdentityColor`. Its contrast color is never named `accentColor`, which reads like SwiftUI's tint.
**Check:** Review.

## Glass and materials
Where glass goes (the control layer only, clear glass over rich media, the one glass card): [UI-33](ui-style.md#33-glass-only-on-the-control-layer).

### 66. A custom floating control uses `glassEffect`
Applied after its appearance modifiers; bars, sheets and menus get glass from iOS. ([Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views), [glassEffect(_:in:)](https://developer.apple.com/documentation/swiftui/view/glasseffect(_:in:)))
**Check:** Review.

### 67. Several glass shapes share one `GlassEffectContainer`
Side by side, so they blend and morph. Never glass on glass: things on glass use fills and vibrancy. ([GlassEffectContainer](https://developer.apple.com/documentation/swiftui/glasseffectcontainer), [Meet Liquid Glass](https://developer.apple.com/videos/play/wwdc2025/219/))
**Check:** Review, over the Gallery's backdrops.

### 68. Variants are Apple's `Glass` values
(`.regular`, `.clear`, `.tint(_:)`, `.interactive()`), passed through, never an enum of ours; "on" is the glass's own tint, not a fill painted inside it. ([Glass](https://developer.apple.com/documentation/swiftui/glass))
**Check:** Review.

### 69. No glass fallbacks of ours
Glass adapts by itself to Reduce Transparency and Increase Contrast, so we never read those settings to swap it. ([HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials))
**Check:** Review: `git grep -n accessibilityReduceTransparency -- '*.swift'` near a `glassEffect`.

## Symbols
Our own symbols, drawn from scratch: [UI-37](ui-style.md#37-our-symbols-are-ours).

### 70. SF Symbols by name, effects through the motion policy
Symbol effects (`symbolEffect`) follow the kit's motion policy like any other motion. ([symbolEffect(_:options:value:)](https://developer.apple.com/documentation/swiftui/view/symboleffect(_:options:value:)), [HIG: SF Symbols](https://developer.apple.com/design/human-interface-guidelines/sf-symbols))
**Check:** Review.

### 71. A custom symbol has a label
So VoiceOver doesn't read its asset name: `Image(_:bundle:label:)`. ([Image(_:variableValue:bundle:label:)](https://developer.apple.com/documentation/swiftui/image/init(_:variablevalue:bundle:label:)))
**Check:** Review, with VoiceOver.

## Motion and haptics
What may animate directly and what's a note or a fix in review: [UI-40](ui-style.md#40-timing-through-the-kits-policy). Scroll-linked effects ([`scrollTransition`](https://developer.apple.com/documentation/swiftui/view/scrolltransition(_:axis:transition:)), [`visualEffect`](https://developer.apple.com/documentation/swiftui/view/visualeffect(_:))): [UI-38](ui-style.md#38-native-motion-first).

### 72. Kit pieces and patterns animate through the kit's policy
`.paced(_:value:moves:)` for implicit animation and `withAnimation(motion.resolve(…))` for explicit, not a raw `.animation(_:value:)` or a read of `accessibilityReduceMotion`. `forgeMotion` combines the app's motion speed with the device's Reduce Motion by itself, so a preview or widget without the root modifier still honors it. ([accessibilityReduceMotion](https://developer.apple.com/documentation/swiftui/environmentvalues/accessibilityreducemotion))
**Check:** Review: `git grep -n -e '\.animation(' -e accessibilityReduceMotion -- 'Packages/ForgeUI/Sources'`.

### 73. Springs from the tokens
`Animation.forge()` is a spring (`.smooth(duration:)`), which keeps its velocity when interrupted; `.forge(duration:easing:)` keeps the token's curve for motion nothing interrupts. ([smooth(duration:extraBounce:)](https://developer.apple.com/documentation/swiftui/animation/smooth(duration:extrabounce:)), [Animate with springs](https://developer.apple.com/videos/play/wwdc2023/10158/))
**Check:** Review.

### 74. Say when it moves
A change that moves, scales or turns something (a sliding selection, a zoom, a pan, a fan-out) passes `moves: true` to `.paced`, or animates with `withAnimation(motion.resolveMovement(…))`; fades and color changes use `.paced(_:value:)` and `motion.resolve(…)`; insertions go through `motion.transition(_:)`.
**Check:** Review, with Reduce Motion on.

### 75. Reduce Motion lands movement at once and fades the rest
The policy does it (UI-39): `motion.resolveMovement` returns nil when motion is reduced, so the change lands at once; `motion.resolve` returns a quick ease-in-out (the `quick` token), and nil only at speed 0; `motion.transition(_:)` turns move and scale transitions into `.opacity`. Information keeps updating; only its animation changes. ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility), [HIG: Motion](https://developer.apple.com/design/human-interface-guidelines/motion))
**Check:** Review with Reduce Motion on; the Gallery's Motion switch.

### 76. Things grow from their source
With the zoom transition, through ForgeUI's `zoomSource` and `zoomTransition`. ([navigationTransition(_:)](https://developer.apple.com/documentation/swiftui/view/navigationtransition(_:)), [matchedTransitionSource(id:in:)](https://developer.apple.com/documentation/swiftui/view/matchedtransitionsource(id:in:)))
**Check:** Review.

### 77. Loops and steps are `phaseAnimator` or `keyframeAnimator`; clocks are `TimelineView`
With a loop's animation from `resolveMovement`; never a `repeatForever` toggle or a loop of `Task.sleep`. ([phaseAnimator(_:trigger:content:animation:)](https://developer.apple.com/documentation/swiftui/view/phaseanimator(_:trigger:content:animation:)), [keyframeAnimator](https://developer.apple.com/documentation/swiftui/view/keyframeanimator(initialvalue:repeating:content:keyframes:)), [TimelineView](https://developer.apple.com/documentation/swiftui/timelineview))
**Check:** Review: `git grep -n -e repeatForever -e 'Task.sleep' -- '*.swift'`.

### 78. Haptics follow people's actions
`sensoryFeedback`, with `condition:` when a Bool trigger should play only one way, and never for something that changes while scrolling. ([sensoryFeedback(_:trigger:condition:)](https://developer.apple.com/documentation/swiftui/view/sensoryfeedback(_:trigger:condition:)), [HIG: Playing haptics](https://developer.apple.com/design/human-interface-guidelines/playing-haptics))
**Check:** Review.

## Accessibility
Apple teaches these from the first lesson ([Accessibility](https://developer.apple.com/documentation/swiftui/view-accessibility)). The minimums (contrast, color, labels and targets, reflow, Reduce Transparency and Increase Contrast) are [UI-41–45](ui-style.md#accessibility).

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
Such as the tab bar's accessory. ([accessibilityShowsLargeContentViewer()](https://developer.apple.com/documentation/swiftui/view/accessibilityshowslargecontentviewer()))
**Check:** Review at an accessibility text size.

### 85. Every gesture on a custom control has an accessibility action
`accessibilityAction(named:)`, `accessibilityAdjustableAction` for a dial or scrubber, `accessibilityZoomAction`, and Magic Tap for the main action. ([accessibilityAdjustableAction(_:)](https://developer.apple.com/documentation/swiftui/view/accessibilityadjustableaction(_:)))
**Check:** Review, with VoiceOver.

### 86. A control drawn by hand reads as its native twin
With `accessibilityRepresentation`; a toggle drawn from a button adds ForgeUI's `toggleTraits(isOn:)` (UI-49), and a selection style adds `.isSelected`. ([accessibilityRepresentation(representation:)](https://developer.apple.com/documentation/swiftui/view/accessibilityrepresentation(representation:)))
**Check:** Review, with VoiceOver.

### 87. Focus and reading order follow what matters
Focus moves with `AccessibilityFocusState` when a tour or overlay changes what matters. Reading order follows the layout, so columns built side by side are a `Layout` that places items in order; `accessibilitySortPriority` orders siblings in one container only and can't interleave two lazy stacks.
**Check:** Review, with VoiceOver.
