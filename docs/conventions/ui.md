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

# Thingforge on iOS: the rules

**Status:** Current ([#233](https://github.com/h3ckman/forge-ios/issues/233), [#260](https://github.com/h3ckman/forge-ios/issues/260), [#310](https://github.com/h3ckman/forge-ios/issues/310)) · **Updated:** 2026-12-17 · **Part of:** forge D-63

The rules every Thingforge iOS screen follows. iOS is the base: SwiftUI's own controls, styles, colors, type and glass, as Apple ships them. These rules only add what Thingforge decides. Apple's [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/) are the reference for everything else, and a rule that rests on a HIG page links it; a rule with no Apple source behind it says it's our own. How the SwiftUI behind these rules is written, with Apple's references, is [`conventions/swiftui.md`](swiftui.md).

**How strictly to read them:** for Apple's intent. Exact where Apple is exact, chosen within what Apple's own apps do where it's loose, and richer than Apple's views when built the way SwiftUI intends: rule 52 says how.

Cite a rule as UI-n. Numbers never change: a retired rule keeps its number and says so, and a new rule takes the next number in the topic it belongs to. Each rule ends with the check that covers it; "Review" means a person looks, in the Gallery or the PR's snapshots. The Gallery bundles these pages and shows them on its Rules tab, and every Gallery entry cites the rules it follows by number ([`gallery.md`](../ui/gallery.md)).

## The parts
The rules are split by topic into three pages, read in this order; this page holds none of its own.

| Page | Topics | Rules |
|---|---|---|
| [`ui-structure.md`](ui-structure.md) | Structure | 1–14, 49, 52 |
| [`ui-presentation.md`](ui-presentation.md) | Presentation, Content | 15–29, 46, 47, 50, 51, 54 |
| [`ui-style.md`](ui-style.md) | Color and glass, Type and symbols, Motion, Accessibility | 30–45, 48, 53 |
