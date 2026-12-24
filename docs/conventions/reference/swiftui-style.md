# How we style SwiftUI: the reference

**Status:** Current · **Updated:** 2026-12-24 · [h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439)

The examples, reasons and Apple sources behind the rules in [`swiftui-style.md`](../swiftui-style.md), one heading per rule that has more to say. The rules, their numbers and their checks live only there.

## Motion and haptics
What may animate directly and what's a note or a fix in review: [UI-40](../ui-style.md#40-timing-through-the-kits-policy). Scroll-linked effects ([`scrollTransition`](https://developer.apple.com/documentation/swiftui/view/scrolltransition(_:axis:transition:)), [`visualEffect`](https://developer.apple.com/documentation/swiftui/view/visualeffect(_:))): [UI-38](../ui-style.md#38-native-motion-first).

## Accessibility
Apple teaches these from the first lesson ([Accessibility](https://developer.apple.com/documentation/swiftui/view-accessibility)). The minimums (contrast, color, labels and targets, reflow, Reduce Transparency and Increase Contrast) are [UI-41–45](../ui-style.md#accessibility).

## SWIFTUI-63
**System colors stay dynamic** ([the rule](../swiftui-style.md#63-system-colors-stay-dynamic))

`.secondary`, the fills and the grouped backgrounds, never token copies of their values, which don't lift in sheets and popovers. ([HIG: Color](https://developer.apple.com/design/human-interface-guidelines/color), [HIG: Dark Mode](https://developer.apple.com/design/human-interface-guidelines/dark-mode))

## SWIFTUI-64
**Text over art uses hierarchical styles** ([the rule](../swiftui-style.md#64-text-over-art-uses-hierarchical-styles))

Set the foreground once and use `.secondary` under it, never a hand-picked white opacity. ([HierarchicalShapeStyle.secondary](https://developer.apple.com/documentation/swiftui/hierarchicalshapestyle/secondary))

## SWIFTUI-65
**A per-item color has the shape of Scrumdinger's `Theme`** ([the rule](../swiftui-style.md#65-a-per-item-color-has-the-shape-of-scrumdingers-theme))

A `String`, `CaseIterable`, `Identifiable`, `Codable` enum naming color sets, each with a color for text on it. Ours is `IdentityColor`. Its contrast color is never named `accentColor`, which reads like SwiftUI's tint.

## SWIFTUI-66
**A custom floating control uses `glassEffect`** ([the rule](../swiftui-style.md#66-a-custom-floating-control-uses-glasseffect))

Applied after its appearance modifiers; bars, sheets and menus get glass from iOS. ([Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views), [glassEffect(_:in:)](https://developer.apple.com/documentation/swiftui/view/glasseffect(_:in:)))

## SWIFTUI-67
**Several glass shapes share one `GlassEffectContainer`** ([the rule](../swiftui-style.md#67-several-glass-shapes-share-one-glasseffectcontainer))

Side by side, so they blend and morph. Never glass on glass: things on glass use fills and vibrancy. ([GlassEffectContainer](https://developer.apple.com/documentation/swiftui/glasseffectcontainer), [Meet Liquid Glass](https://developer.apple.com/videos/play/wwdc2025/219/))

## SWIFTUI-68
**Variants are Apple's `Glass` values** ([the rule](../swiftui-style.md#68-variants-are-apples-glass-values))

(`.regular`, `.clear`, `.tint(_:)`, `.interactive()`), passed through, never an enum of ours; "on" is the glass's own tint, not a fill painted inside it. ([Glass](https://developer.apple.com/documentation/swiftui/glass))

## SWIFTUI-69
**No glass fallbacks of ours** ([the rule](../swiftui-style.md#69-no-glass-fallbacks-of-ours))

Glass adapts by itself to Reduce Transparency and Increase Contrast, so we never read those settings to swap it. ([HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials))

## SWIFTUI-70
**SF Symbols by name, effects through the motion policy** ([the rule](../swiftui-style.md#70-sf-symbols-by-name-effects-through-the-motion-policy))

Symbol effects (`symbolEffect`) follow the kit's motion policy like any other motion. ([symbolEffect(_:options:value:)](https://developer.apple.com/documentation/swiftui/view/symboleffect(_:options:value:)), [HIG: SF Symbols](https://developer.apple.com/design/human-interface-guidelines/sf-symbols))

## SWIFTUI-71
**A custom symbol has a label** ([the rule](../swiftui-style.md#71-a-custom-symbol-has-a-label))

So VoiceOver doesn't read its asset name: `Image(_:bundle:label:)`. ([Image(_:variableValue:bundle:label:)](https://developer.apple.com/documentation/swiftui/image/init(_:variablevalue:bundle:label:)))

## SWIFTUI-72
**Kit pieces and patterns animate through the kit's policy** ([the rule](../swiftui-style.md#72-kit-pieces-and-patterns-animate-through-the-kits-policy))

`.paced(_:value:moves:)` for implicit animation and `withAnimation(motion.resolve(…))` for explicit, not a raw `.animation(_:value:)` or a read of `accessibilityReduceMotion`. `forgeMotion` combines the app's motion speed with the device's Reduce Motion by itself, so a preview or widget without the root modifier still honors it. ([accessibilityReduceMotion](https://developer.apple.com/documentation/swiftui/environmentvalues/accessibilityreducemotion))

## SWIFTUI-73
**Springs from the tokens** ([the rule](../swiftui-style.md#73-springs-from-the-tokens))

`Animation.forge()` is a spring (`.smooth(duration:)`), which keeps its velocity when interrupted; `.forge(duration:easing:)` keeps the token's curve for motion nothing interrupts. ([smooth(duration:extraBounce:)](https://developer.apple.com/documentation/swiftui/animation/smooth(duration:extrabounce:)), [Animate with springs](https://developer.apple.com/videos/play/wwdc2023/10158/))

## SWIFTUI-74
**Say when it moves** ([the rule](../swiftui-style.md#74-say-when-it-moves))

A change that moves, scales or turns something (a sliding selection, a zoom, a pan, a fan-out) passes `moves: true` to `.paced`, or animates with `withAnimation(motion.resolveMovement(…))`; fades and color changes use `.paced(_:value:)` and `motion.resolve(…)`; insertions go through `motion.transition(_:)`.

## SWIFTUI-75
**Reduce Motion lands movement at once and fades the rest** ([the rule](../swiftui-style.md#75-reduce-motion-lands-movement-at-once-and-fades-the-rest))

The policy does it (UI-39): `motion.resolveMovement` returns nil when motion is reduced, so the change lands at once; `motion.resolve` returns a quick ease-in-out (the `quick` token), and nil only at speed 0; `motion.transition(_:)` turns move and scale transitions into `.opacity`. Information keeps updating; only its animation changes. ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility), [HIG: Motion](https://developer.apple.com/design/human-interface-guidelines/motion))

## SWIFTUI-76
**Things grow from their source** ([the rule](../swiftui-style.md#76-things-grow-from-their-source))

With the zoom transition, through ForgeUI's `zoomSource` and `zoomTransition`. ([navigationTransition(_:)](https://developer.apple.com/documentation/swiftui/view/navigationtransition(_:)), [matchedTransitionSource(id:in:)](https://developer.apple.com/documentation/swiftui/view/matchedtransitionsource(id:in:)))

## SWIFTUI-77
**Loops and steps are `phaseAnimator` or `keyframeAnimator`; clocks are `TimelineView`** ([the rule](../swiftui-style.md#77-loops-and-steps-are-phaseanimator-or-keyframeanimator-clocks-are-timelineview))

With a loop's animation from `resolveMovement`; never a `repeatForever` toggle or a loop of `Task.sleep`. ([phaseAnimator(_:trigger:content:animation:)](https://developer.apple.com/documentation/swiftui/view/phaseanimator(_:trigger:content:animation:)), [keyframeAnimator](https://developer.apple.com/documentation/swiftui/view/keyframeanimator(initialvalue:repeating:content:keyframes:)), [TimelineView](https://developer.apple.com/documentation/swiftui/timelineview))

## SWIFTUI-78
**Haptics follow people's actions** ([the rule](../swiftui-style.md#78-haptics-follow-peoples-actions))

`sensoryFeedback`, with `condition:` when a Bool trigger should play only one way, and never for something that changes while scrolling. ([sensoryFeedback(_:trigger:condition:)](https://developer.apple.com/documentation/swiftui/view/sensoryfeedback(_:trigger:condition:)), [HIG: Playing haptics](https://developer.apple.com/design/human-interface-guidelines/playing-haptics))

## SWIFTUI-84
**Items that must stay small show the large content viewer** ([the rule](../swiftui-style.md#84-items-that-must-stay-small-show-the-large-content-viewer))

Such as the tab bar's accessory. ([accessibilityShowsLargeContentViewer()](https://developer.apple.com/documentation/swiftui/view/accessibilityshowslargecontentviewer()))

## SWIFTUI-85
**Every gesture on a custom control has an accessibility action** ([the rule](../swiftui-style.md#85-every-gesture-on-a-custom-control-has-an-accessibility-action))

`accessibilityAction(named:)`, `accessibilityAdjustableAction` for a dial or scrubber, `accessibilityZoomAction`, and Magic Tap for the main action. ([accessibilityAdjustableAction(_:)](https://developer.apple.com/documentation/swiftui/view/accessibilityadjustableaction(_:)))

## SWIFTUI-86
**A control drawn by hand reads as its native twin** ([the rule](../swiftui-style.md#86-a-control-drawn-by-hand-reads-as-its-native-twin))

With `accessibilityRepresentation`; a toggle drawn from a button adds ForgeUI's `toggleTraits(isOn:)` (UI-49), and a selection style adds `.isSelected`. ([accessibilityRepresentation(representation:)](https://developer.apple.com/documentation/swiftui/view/accessibilityrepresentation(representation:)))

## SWIFTUI-87
**Focus and reading order follow what matters** ([the rule](../swiftui-style.md#87-focus-and-reading-order-follow-what-matters))

Focus moves with `AccessibilityFocusState` when a tour or overlay changes what matters. Reading order follows the layout, so columns built side by side are a `Layout` that places items in order; `accessibilitySortPriority` orders siblings in one container only and can't interleave two lazy stacks.
