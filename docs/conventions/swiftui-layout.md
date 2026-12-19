---
paths:
  - "{App,Gallery}/Sources/**/*.swift"
  - "Extensions/**/*.swift"
  - "Packages/{ForgeUI,ModelViewer,CaptureKit,LiveActivityShared}/Sources/**/*.swift"
---

# How we lay out SwiftUI

**Status:** Current ([#245](https://github.com/h3ckman/forge-ios/issues/245), [#260](https://github.com/h3ckman/forge-ios/issues/260), [#310](https://github.com/h3ckman/forge-ios/issues/310)) · **Updated:** 2026-12-17 · **Part of:** forge D-63; the research behind it is forge `docs/research/apple-tutorials.md`

Stacks, layout, lists and cards, SWIFTUI-18–39: part of [`swiftui.md`](swiftui.md), the SwiftUI rulebook. Read its *How to use this page* first.

## Stacks and layout

### 18. `.leading` and `.trailing`, never left and right
So layouts mirror for right-to-left languages. `Spacer()` pushes groups apart. ([Using stacks to arrange views](https://developer.apple.com/tutorials/app-dev-training/using-stacks-to-arrange-views))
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
`LazyVGrid` with `GridItem(.adaptive(minimum:))` reflows by width. It reflows at the largest text sizes only when the minimum scales too: a `@ScaledMetric`, or doubled at the accessibility sizes (UI-44). ([LazyVGrid](https://developer.apple.com/documentation/swiftui/lazyvgrid), [ScaledMetric](https://developer.apple.com/documentation/swiftui/scaledmetric))
**Check:** Review; snapshots at `accessibility3`.

## Layout
Which decides structure and which decides density, Apple's size class or our layout classes, is [UI-3](ui-structure.md#3-iphone-and-ipad-together).

### 23. Structure switches on the size class; density on `WorkspaceLayout`
`NavigationSplitView` and `.inspector` already switch on the size class; our layout classes come from ForgeUI's `WorkspaceLayout`, measured from the width. The two can disagree: an iPhone in landscape is wide but compact. ([HIG: Layout](https://developer.apple.com/design/human-interface-guidelines/layout), [NavigationSplitView](https://developer.apple.com/documentation/swiftui/navigationsplitview))
**Check:** Review; snapshots at iPhone and iPad.

### 24. Components choose with `ViewThatFits`
The first child that fits. ([ViewThatFits](https://developer.apple.com/documentation/swiftui/viewthatfits))
**Check:** Review.

### 25. A container that changes keeps its children's state with `AnyLayout`
(`HStackLayout` or `VStackLayout`, at the accessibility sizes or a wider window), never an `if` that swaps two stacks. ([AnyLayout](https://developer.apple.com/documentation/swiftui/anylayout))
**Check:** Review.

### 26. Write a `Layout` or a `Shape` when stacks and grids can't place it
(`FlowLayout`, `SplitLayout`), rather than measuring in a `GeometryReader`. A layout proposes sizes to its subviews and never lets one grow past its bounds. ([Layout](https://developer.apple.com/documentation/swiftui/layout), [Shape](https://developer.apple.com/documentation/swiftui/shape))
**Check:** Review: `git grep -n GeometryReader -- '*.swift'`.

### 27. Read a size with `onGeometryChange`
Not a `GeometryReader` that takes over the layout; `containerRelativeFrame` sizes a view as a share of its container. ([onGeometryChange(for:of:action:)](https://developer.apple.com/documentation/swiftui/view/ongeometrychange(for:of:action:)), [containerRelativeFrame](https://developer.apple.com/documentation/swiftui/view/containerrelativeframe(_:alignment:)))
**Check:** Review: `git grep -n GeometryReader -- '*.swift'`.

### 28. Bars pinned to an edge use `safeAreaBar`
ForgeUI's `stickyBar`, which carries the scroll edge effect so content fades under them; `safeAreaInset` is for something transient, such as a banner. ([safeAreaBar(edge:alignment:spacing:content:)](https://developer.apple.com/documentation/swiftui/view/safeareabar(edge:alignment:spacing:content:)), [safeAreaInset(edge:alignment:spacing:content:)](https://developer.apple.com/documentation/swiftui/view/safeareainset(edge:alignment:spacing:content:)))
**Check:** Review.

### 29. A scroll view's inset is `contentMargins`
Never padding inside it. ([contentMargins(_:_:for:)](https://developer.apple.com/documentation/swiftui/view/contentmargins(_:_:for:)))
**Check:** Review.

## Lists
What a list is, rows in a card (`RowsCard`, and `CardRows` in snippets, widgets and Live Activities) and never dividers drawn by hand: [UI-51](ui-presentation.md#51-a-list-is-a-list). An empty list's `ContentUnavailableView`: [UI-22](ui-presentation.md#22-empty-loading-and-error).

### 30. A list's data is `Identifiable`, its sections titled
A `List` (or a `Form` for settings and editors) over `Identifiable` data, in `Section("…")`s. ([Displaying data in a list](https://developer.apple.com/tutorials/app-dev-training/displaying-data-in-a-list))
**Check:** Review: `ForEach` over indices.

### 31. Row actions and colors are the list's
Rows are `Label`s and `LabeledContent`, with `.swipeActions` or `.onDelete` and `.onMove` for row actions and `.listRowBackground(_:)` for a row's color. ([LabeledContent](https://developer.apple.com/documentation/swiftui/labeledcontent), [swipeActions](https://developer.apple.com/documentation/swiftui/view/swipeactions(edge:allowsfullswipe:content:)))
**Check:** Review.

### 32. A row that opens something is `NavigationLink(value:)`
Which draws the system's chevron (UI-10). ([HIG: Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables))
**Check:** Review: a chevron drawn by hand.

### 33. Choosing one of a list is a `Picker`
With `.pickerStyle(.inline)` in the `List`: it draws the check and the selected trait. ([Picker](https://developer.apple.com/documentation/swiftui/picker))
**Check:** Review: a checkmark drawn by hand.

### 34. Editing and selection take a writable `EditMode` binding
Never `.constant`, so the system can change it. ([List](https://developer.apple.com/documentation/swiftui/list), [EditMode](https://developer.apple.com/documentation/swiftui/editmode))
**Check:** Review: `git grep -n 'editMode, .constant' -- '*.swift'`.

### 35. Context menus give a preview
Of the item they act on. ([contextMenu(menuItems:preview:)](https://developer.apple.com/documentation/swiftui/view/contextmenu(menuitems:preview:)), [HIG: Context menus](https://developer.apple.com/design/human-interface-guidelines/context-menus))
**Check:** Review.

## Cards
SwiftUI has no card container. What a card is, the two native containers it's a look on, its edge and size from the environment, and a card in a `List` row: [UI-50](ui-presentation.md#50-cards) (decision C1). A tappable card as a button style is the same idea as Apple's only card API, tvOS's [`CardButtonStyle`](https://developer.apple.com/documentation/swiftui/cardbuttonstyle) (tvOS-only, and a `PrimitiveButtonStyle`). These rules say how it's written.

### 36. A control inside a card that opens something sits beside the card's button, not in its label
An overlay from outside, or an accessibility action. A button's label is its content, so a control inside it can't be reached on its own. ([Button](https://developer.apple.com/documentation/swiftui/button))
**Check:** Review, with VoiceOver: the control is reached on its own.

### 37. Card variants are styles, sized and filled by the environment
Named for the look with a static short form (`extension GroupBoxStyle where Self == CardGroupBoxStyle { static var card: … }`), as Apple names `.bordered` and `.iconOnly`. Size and fill follow `controlSize` and `backgroundStyle` where Apple has a value for it; the kit's card options carry the rest, set once on a container (our own rule, modeled on `controlSize`). ([LabelStyle](https://developer.apple.com/documentation/swiftui/labelstyle), [ButtonStyle](https://developer.apple.com/documentation/swiftui/buttonstyle), [controlSize](https://developer.apple.com/documentation/swiftui/view/controlsize(_:)), [backgroundStyle](https://developer.apple.com/documentation/swiftui/view/backgroundstyle(_:)))
**Check:** Review; `RegistryTests.everyPublicStyleHasAnEntry`.

### 38. A card in a `List` row is a `VStack`
Of a headline and `Label`s, with no card style: the row is the card. ([Creating a card view](https://developer.apple.com/tutorials/app-dev-training/creating-a-card-view))
**Check:** Review.

### 39. Shapes inside a card are concentric
With it (`ConcentricRectangle`); the card style sets the container shape, so callers don't. ([ConcentricRectangle](https://developer.apple.com/documentation/swiftui/concentricrectangle), [containerShape(_:)](https://developer.apple.com/documentation/swiftui/view/containershape(_:)-3br47))
**Check:** Review.
