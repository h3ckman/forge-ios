# Thingforge on iOS: the rules: the reference

**Status:** Current · **Updated:** 2026-12-24 · [h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439)

What the UI rules in [`ui.md`](../ui.md) rest on, and how strictly to read them. The rules, their numbers and their checks live only in its parts; each part's examples, reasons and Apple sources are in the reference doc of the same name beside this one.

## What the rules rest on
The rules every Thingforge iOS screen follows. iOS is the base: SwiftUI's own controls, styles, colors, type and glass, as Apple ships them. These rules only add what Thingforge decides. Apple's [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/) are the reference for everything else, and a rule that rests on a HIG page links it in its reference entry; a rule with no Apple source behind it says it's our own. How the SwiftUI behind these rules is written is [`conventions/swiftui.md`](../swiftui.md), with Apple's references in [its reference doc](swiftui.md#apples-references).

## How strictly to read them
For Apple's intent. Exact where Apple is exact, chosen within what Apple's own apps do where it's loose, and richer than Apple's views when built the way SwiftUI intends: rule 52 says how.
