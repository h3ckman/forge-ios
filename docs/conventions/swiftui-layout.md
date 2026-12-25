---
paths:
  - "{App,Gallery}/Sources/**/*.swift"
  - "Extensions/**/*.swift"
  - "Packages/{ForgeUI,ModelViewer,CaptureKit,LiveActivityShared}/Sources/**/*.swift"
---

# How we lay out SwiftUI

**Status:** Current ([#245](https://github.com/h3ckman/forge-ios/issues/245), [#260](https://github.com/h3ckman/forge-ios/issues/260), [#310](https://github.com/h3ckman/forge-ios/issues/310), [h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439)) · **Updated:** 2026-12-24 · **Part of:** forge D-63; the research behind it is forge `docs/research/apple-tutorials.md`

Stacks, layout, lists and cards, SWIFTUI-18–39: part of [`swiftui.md`](swiftui.md), the SwiftUI rulebook. Read its [*How to use this page*](reference/swiftui.md#how-to-use-this-page) first. Each rule's examples, reasons and Apple sources are in [`reference/swiftui-layout.md`](reference/swiftui-layout.md), under its number.

## Stacks and layout

### 18. `.leading` and `.trailing`, never left and right
So layouts mirror for right-to-left languages; `Spacer()` pushes groups apart. [More](reference/swiftui-layout.md#swiftui-18)
**Check:** Review, with a right-to-left preview.

### 19. A bare `.padding()`
Takes the platform's default; name edges only for the exception.
**Check:** Review.

### 20. Spacing from tokens in the kit, from the system on pages
Kit components space their parts with ForgeTokens (`Tokens.Spacing`), as design values; pages and their margins take the system default. The Gallery's stage sizes are exempt.
**Check:** Review (the no-literals lint covers colors and font sizes, not spacing).

### 21. Modifiers on a container apply to its children
(`HStack { … }.font(.caption)`), and their order matters.
**Check:** Review.

### 22. Grids adapt
`LazyVGrid` with `GridItem(.adaptive(minimum:))`, its minimum scaled (a `@ScaledMetric`, or doubled at the accessibility sizes, UI-44) so it reflows at the largest text sizes. [More](reference/swiftui-layout.md#swiftui-22)
**Check:** Review; snapshots at `accessibility3`.

## Layout
Which decides structure and which decides density, Apple's size class or our layout classes, is [UI-3](ui-structure.md#3-iphone-and-ipad-together).

### 23. Structure switches on the size class; density on `WorkspaceLayout`
`NavigationSplitView` and `.inspector` switch on the size class; our layout classes come from ForgeUI's `WorkspaceLayout`, by width, and the two can disagree. [More](reference/swiftui-layout.md#swiftui-23)
**Check:** Review; snapshots at iPhone and iPad.

### 24. Components choose with `ViewThatFits`
The first child that fits. [More](reference/swiftui-layout.md#swiftui-24)
**Check:** Review.

### 25. A container that changes keeps its children's state with `AnyLayout`
(`HStackLayout` or `VStackLayout`), never an `if` that swaps two stacks. [More](reference/swiftui-layout.md#swiftui-25)
**Check:** Review.

### 26. Write a `Layout` or a `Shape` when stacks and grids can't place it
Rather than measuring in a `GeometryReader`; a layout proposes sizes to its subviews and never lets one grow past its bounds. [More](reference/swiftui-layout.md#swiftui-26)
**Check:** Review: `git grep -n GeometryReader -- '*.swift'`.

### 27. Read a size with `onGeometryChange`
Not a `GeometryReader` that takes over the layout; `containerRelativeFrame` sizes a view as a share of its container. [More](reference/swiftui-layout.md#swiftui-27)
**Check:** Review: `git grep -n GeometryReader -- '*.swift'`.

### 28. Bars pinned to an edge use `stickyBar`
ForgeUI's, which blurs the page under them; never `safeAreaBar` directly under a large title, and `safeAreaInset` only for something transient, such as a banner. [More](reference/swiftui-layout.md#swiftui-28)
**Check:** Review.

### 29. A scroll view's inset is `contentMargins`
Never padding inside it. [More](reference/swiftui-layout.md#swiftui-29)
**Check:** Review.

## Lists
What a list is, rows in a card (`RowsCard`, and `CardRows` in snippets, widgets and Live Activities) and never dividers drawn by hand: [UI-51](ui-presentation.md#51-a-list-is-a-list). An empty list's `ContentUnavailableView`: [UI-22](ui-presentation.md#22-empty-loading-and-error).

### 30. A list's data is `Identifiable`, its sections titled
A `List` (or a `Form` for settings and editors) over `Identifiable` data, in `Section("…")`s. [More](reference/swiftui-layout.md#swiftui-30)
**Check:** Review: `ForEach` over indices.

### 31. Row actions and colors are the list's
Rows are `Label`s and `LabeledContent`, with `.swipeActions`, `.onDelete` and `.onMove` for row actions and `.listRowBackground(_:)` for a row's color. [More](reference/swiftui-layout.md#swiftui-31)
**Check:** Review.

### 32. A row that opens something is `NavigationLink(value:)`
Which draws the system's chevron (UI-10). [More](reference/swiftui-layout.md#swiftui-32)
**Check:** Review: a chevron drawn by hand.

### 33. Choosing one of a list is a `Picker`
With `.pickerStyle(.inline)` in the `List`: it draws the check and the selected trait. [More](reference/swiftui-layout.md#swiftui-33)
**Check:** Review: a checkmark drawn by hand.

### 34. Editing and selection take a writable `EditMode` binding
Never `.constant`, so the system can change it. [More](reference/swiftui-layout.md#swiftui-34)
**Check:** Review: `git grep -n 'editMode, .constant' -- '*.swift'`.

### 35. Context menus give a preview
Of the item they act on. [More](reference/swiftui-layout.md#swiftui-35)
**Check:** Review.

## Cards
What a card is and how it sits in a `List` row: [UI-50](ui-presentation.md#50-cards) (decision C1); these rules say how it's written.

### 36. A control inside a card that opens something sits beside the card's button, not in its label
An overlay from outside, or an accessibility action, so it can be reached on its own. [More](reference/swiftui-layout.md#swiftui-36)
**Check:** Review, with VoiceOver: the control is reached on its own.

### 37. Card variants are styles, sized and filled by the environment
Named for the look with a static short form (`.card`); size and fill follow `controlSize` and `backgroundStyle`, and the kit's card options, set once on a container, carry the rest. [More](reference/swiftui-layout.md#swiftui-37)
**Check:** Review; `RegistryTests.everyPublicStyleHasAnEntry`.

### 38. A card in a `List` row is a `VStack`
Of a headline and `Label`s, with no card style: the row is the card. [More](reference/swiftui-layout.md#swiftui-38)
**Check:** Review.

### 39. Shapes inside a card are concentric
With it (`ConcentricRectangle`); the card style sets the container shape, so callers don't. [More](reference/swiftui-layout.md#swiftui-39)
**Check:** Review.
