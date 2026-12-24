---
paths:
  - "{App,Gallery}/Sources/**/*.swift"
  - "Extensions/**/*.{swift,xcstrings}"
  - "Packages/{ForgeUI,LiveActivityShared,ModelViewer,CaptureKit}/Sources/**/*.{swift,xcstrings}"
  - "Packages/ForgeTokens/Sources/ForgeTokens/**/*.swift"
  - "App/Resources/Strings/*.xcstrings"
---

# Thingforge on iOS: the rules

**Status:** Current ([#233](https://github.com/h3ckman/forge-ios/issues/233), [#260](https://github.com/h3ckman/forge-ios/issues/260), [#310](https://github.com/h3ckman/forge-ios/issues/310), [h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439)) · **Updated:** 2026-12-24 · **Part of:** forge D-63

Cite a rule as UI-n. Numbers never change: a retired rule keeps its number and says so, and a new rule takes the next number in the topic it belongs to. Each rule ends with the check that covers it; "Review" means a person looks, in the Gallery or the PR's snapshots. The Gallery bundles these pages and shows them on its Rules tab, and every Gallery entry cites the rules it follows by number ([`gallery.md`](../ui/gallery.md)).

What the rules rest on, Apple's Human Interface Guidelines, and how strictly to read them: [`reference/ui.md`](reference/ui.md); each part's examples, reasons and Apple sources are in its own reference doc beside it.

## The parts
The rules are split by topic into three pages, read in this order; this page holds none of its own.

| Page | Topics | Rules |
|---|---|---|
| [`ui-structure.md`](ui-structure.md) | Structure | 1–14, 49, 52 |
| [`ui-presentation.md`](ui-presentation.md) | Presentation, Content | 15–29, 46, 47, 50, 51, 54 |
| [`ui-style.md`](ui-style.md) | Color and glass, Type and symbols, Motion, Accessibility | 30–45, 48, 53 |
