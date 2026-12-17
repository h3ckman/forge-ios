---
paths:
  - "{App,Gallery}/Sources/**/*.swift"
  - "Extensions/**/*.swift"
  - "Packages/{ForgeUI,ModelViewer,CaptureKit,LiveActivityShared}/Sources/**/*.swift"
---

# How we style SwiftUI

**Status:** Current ([#245](https://github.com/h3ckman/forge-ios/issues/245), [#260](https://github.com/h3ckman/forge-ios/issues/260)) · **Updated:** 2026-12-16 · **Part of:** forge D-63; the research behind it is forge `docs/research/apple-tutorials.md`

Theming, glass, symbols, motion and accessibility: part of [`swiftui.md`](swiftui.md), the SwiftUI rulebook. Read its *How to use this page* first.

## Theming
- **The tint is the `AccentColor` asset,** read as `.tint` (or the kit's `tintColor` where an API needs a `Color`); never a color named in code (UI-30). ([tint(_:)](https://developer.apple.com/documentation/swiftui/view/tint(_:)), [TintShapeStyle](https://developer.apple.com/documentation/swiftui/tintshapestyle))
- **A person's look is values, never branches** (UI-53): `.appAppearance(_:)` once at the root, `@Environment(\.tintColor)` for the accent as a `Color`, and the change made inside `withAnimation`. `\.tintColor` is the chosen accent, or `Color.assetAccent` (the asset's AccentColor) under the app's own: a concrete color, safe to pass to `.tint(_:)`. Below the root, never `.tint(nil)`, a conditional such as `.tint(isOn ? .red : nil)` included (UI-53). ([tint(_:)](https://developer.apple.com/documentation/swiftui/view/tint(_:)), [preferredColorScheme(_:)](https://developer.apple.com/documentation/swiftui/view/preferredcolorscheme(_:)))
- **System colors stay dynamic:** `.secondary`, the fills and the grouped backgrounds, never token copies of their values, which don't lift in sheets and popovers. ([HIG: Color](https://developer.apple.com/design/human-interface-guidelines/color), [HIG: Dark Mode](https://developer.apple.com/design/human-interface-guidelines/dark-mode))
- **Product colors are ForgeTokens' named colors** (printer states, heat, filament), never stand-ins for the tint (UI-32).
- **Text over art uses hierarchical styles:** set the foreground once and use `.secondary` under it, never a hand-picked white opacity. ([HierarchicalShapeStyle.secondary](https://developer.apple.com/documentation/swiftui/hierarchicalshapestyle/secondary))
- **A per-item color has the shape of Scrumdinger's `Theme`:** a `String`, `CaseIterable`, `Identifiable`, `Codable` enum naming color sets, each with a color for text on it. Ours is `IdentityColor`. Its contrast color is never named `accentColor`, which reads like SwiftUI's tint.

## Glass and materials
- **Glass is the control layer** (UI-33): bars, sheets and menus get it from iOS; a custom floating control uses `glassEffect`, applied after its appearance modifiers. ([Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views), [glassEffect(_:in:)](https://developer.apple.com/documentation/swiftui/view/glasseffect(_:in:)))
- **Several glass shapes share one `GlassEffectContainer`,** side by side, so they blend and morph. Never glass on glass: things on glass use fills and vibrancy. ([GlassEffectContainer](https://developer.apple.com/documentation/swiftui/glasseffectcontainer), [Meet Liquid Glass](https://developer.apple.com/videos/play/wwdc2025/219/))
- **Variants are Apple's `Glass` values** (`.regular`, `.clear`, `.tint(_:)`, `.interactive()`), passed through, never an enum of ours; "on" is the glass's own tint, not a fill painted inside it. ([Glass](https://developer.apple.com/documentation/swiftui/glass))
- **No fallbacks of ours:** glass adapts by itself to Reduce Transparency and Increase Contrast. ([HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials))
- **Clear glass only over rich media,** with a dimming layer when it's bright. Content over a picture uses a standard material with hierarchical text styles. ([HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials))

## Symbols
- **SF Symbols by name;** symbol effects (`symbolEffect`) follow the kit's motion policy like any other motion. ([symbolEffect(_:options:value:)](https://developer.apple.com/documentation/swiftui/view/symboleffect(_:options:value:)), [HIG: SF Symbols](https://developer.apple.com/design/human-interface-guidelines/sf-symbols))
- **A custom symbol has a label,** so VoiceOver doesn't read its asset name: `Image(_:bundle:label:)`. ([Image(_:variableValue:bundle:label:)](https://developer.apple.com/documentation/swiftui/image/init(_:variablevalue:bundle:label:)))
- **Our custom symbols use template v5.0 with no Draw annotations,** so `.drawOn` and the draw variable mode work only on Apple's symbols (UI-37).

## Motion and haptics
- **Through the kit's policy, in kit pieces and patterns:** `.paced(_:value:moves:)` for implicit animation and `withAnimation(motion.resolve(…))` for explicit, not a raw `.animation(_:value:)` or a read of `accessibilityReduceMotion`. Entries and scenes may animate directly; that, and an exact curve or duration, is a note, while Reduce Motion, a lost animation or a glitch is a fix (UI-40). `forgeMotion` combines the app's motion speed with the device's Reduce Motion by itself, so a preview or widget without the root modifier still honors it. ([accessibilityReduceMotion](https://developer.apple.com/documentation/swiftui/environmentvalues/accessibilityreducemotion))
- **Springs from the tokens:** `Animation.forge()` is a spring (`.smooth(duration:)`), which keeps its velocity when interrupted; `.forge(duration:easing:)` keeps the token's curve for motion nothing interrupts. ([smooth(duration:extraBounce:)](https://developer.apple.com/documentation/swiftui/animation/smooth(duration:extrabounce:)), [Animate with springs](https://developer.apple.com/videos/play/wwdc2023/10158/))
- **Say when it moves:** a change that moves, scales or turns something (a sliding selection, a zoom, a pan, a fan-out) passes `moves: true` to `.paced`, or animates with `withAnimation(motion.resolveMovement(…))`; fades and color changes use `.paced(_:value:)` and `motion.resolve(…)`; insertions go through `motion.transition(_:)`. A loop is a `phaseAnimator` or `TimelineView` with its animation from `resolveMovement`, never a `Task.sleep` loop. ([phaseAnimator(_:content:animation:)](https://developer.apple.com/documentation/swiftui/view/phaseanimator(_:content:animation:)))
- **Reduce Motion lands movement at once, fades the rest,** and stops decorative loops (UI-39): `motion.resolveMovement` returns nil when motion is reduced, so the change lands at once; `motion.resolve` returns a quick ease-in-out (the `quick` token), and nil only at speed 0; `motion.transition(_:)` turns move and scale transitions into `.opacity`. Information keeps updating; only its animation changes. ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility), [HIG: Motion](https://developer.apple.com/design/human-interface-guidelines/motion))
- **Things grow from their source** with the zoom transition, through ForgeUI's `zoomSource` and `zoomTransition`. ([navigationTransition(_:)](https://developer.apple.com/documentation/swiftui/view/navigationtransition(_:)), [matchedTransitionSource(id:in:)](https://developer.apple.com/documentation/swiftui/view/matchedtransitionsource(id:in:)))
- **Loops and steps are `phaseAnimator` or `keyframeAnimator`; clocks are `TimelineView`,** never a `repeatForever` toggle or a loop of `Task.sleep`. ([phaseAnimator(_:trigger:content:animation:)](https://developer.apple.com/documentation/swiftui/view/phaseanimator(_:trigger:content:animation:)), [keyframeAnimator](https://developer.apple.com/documentation/swiftui/view/keyframeanimator(initialvalue:repeating:content:keyframes:)), [TimelineView](https://developer.apple.com/documentation/swiftui/timelineview))
- **Scroll-linked effects are subtle** (`scrollTransition`, `visualEffect`), explain where something is, and stop with Reduce Motion (UI-38). ([scrollTransition(_:axis:transition:)](https://developer.apple.com/documentation/swiftui/view/scrolltransition(_:axis:transition:)), [visualEffect(_:)](https://developer.apple.com/documentation/swiftui/view/visualeffect(_:)))
- **Haptics follow people's actions:** `sensoryFeedback`, with `condition:` when a Bool trigger should play only one way, and never for something that changes while scrolling. ([sensoryFeedback(_:trigger:condition:)](https://developer.apple.com/documentation/swiftui/view/sensoryfeedback(_:trigger:condition:)), [HIG: Playing haptics](https://developer.apple.com/design/human-interface-guidelines/playing-haptics))

## Accessibility
Apple teaches these from the first lesson. ([Accessibility](https://developer.apple.com/documentation/swiftui/view-accessibility))
- **Combine label-and-value rows:** `.accessibilityElement(children: .combine)`; a summarized group uses `.ignore` with its own label and value.
- **Card and section titles are headers:** `.accessibilityAddTraits(.isHeader)`.
- **Every icon-only button has a label,** usually from `Label` with `.labelStyle(.iconOnly)` rather than an image alone.
- **Units are spoken in words** ("10 minute print"), not read as symbols.
- **A slider speaks its value;** a visible duplicate of it is hidden from VoiceOver.
- **Text scales and layouts reflow;** contrast follows UI-41 in Light and Dark (UI-41, UI-44).
- **Items that must stay small,** such as the tab bar's accessory, show the large content viewer. ([accessibilityShowsLargeContentViewer()](https://developer.apple.com/documentation/swiftui/view/accessibilityshowslargecontentviewer()))

**Custom controls**
- **Every gesture has an accessibility action:** `accessibilityAction(named:)`, `accessibilityAdjustableAction` for a dial or scrubber, `accessibilityZoomAction`, and Magic Tap for the main action.
- **A control drawn by hand reads as its native twin** with `accessibilityRepresentation`; a toggle drawn from a button adds `toggleTraits(isOn:)`, and a selection style adds `.isSelected`.
- **Focus moves with `AccessibilityFocusState`** when a tour or overlay changes what matters.
- **Reading order follows the layout,** so columns built side by side are a `Layout` that places items in order. `accessibilitySortPriority` orders siblings in one container only; it can't interleave two lazy stacks.
- ([accessibilityAdjustableAction(_:)](https://developer.apple.com/documentation/swiftui/view/accessibilityadjustableaction(_:)), [accessibilityRepresentation(representation:)](https://developer.apple.com/documentation/swiftui/view/accessibilityrepresentation(representation:)))
