---
paths:
  - "{App,Gallery}/Sources/**/*.swift"
  - "Extensions/**/*.swift"
  - "Packages/{ForgeUI,ModelViewer,CaptureKit,LiveActivityShared}/Sources/**/*.swift"
---

# How we lay out SwiftUI

**Status:** Current ([#245](https://github.com/h3ckman/forge-ios/issues/245), [#260](https://github.com/h3ckman/forge-ios/issues/260)) · **Updated:** 2026-12-16 · **Part of:** forge D-63; the research behind it is forge `docs/research/apple-tutorials.md`

Stacks, layout, lists and cards: part of [`swiftui.md`](swiftui.md), the SwiftUI rulebook. Read its *How to use this page* first.

## Stacks and layout
- **`.leading` and `.trailing`,** never left and right, so layouts mirror for right-to-left languages. `Spacer()` pushes groups apart. ([Using stacks to arrange views](https://developer.apple.com/tutorials/app-dev-training/using-stacks-to-arrange-views))
- **A bare `.padding()`** takes the platform's default; name edges only for the exception.
- **Spacing:** kit components space their parts with ForgeTokens (`Tokens.Spacing`), as design values; pages and their margins take the system default. The lint covers literal colors and font sizes; spacing is a review's job, and the Gallery's stage sizes are exempt.
- **Modifiers on a container apply to its children** (`HStack { … }.font(.caption)`), and their order matters.
- **Grids adapt:** `LazyVGrid` with `GridItem(.adaptive(minimum:))` reflows by width. It reflows at the largest text sizes only when the minimum scales too: a `@ScaledMetric`, or doubled at the accessibility sizes (UI-44). ([LazyVGrid](https://developer.apple.com/documentation/swiftui/lazyvgrid), [ScaledMetric](https://developer.apple.com/documentation/swiftui/scaledmetric))

## Layout
- **Apple's size class decides structure:** compact or regular, set by iOS from the device, the window and multitasking. The tab bar or sidebar, split-view columns, and a sheet or an inspector all switch on it, and `NavigationSplitView` and `.inspector` already do. ([HIG: Layout](https://developer.apple.com/design/human-interface-guidelines/layout), [NavigationSplitView](https://developer.apple.com/documentation/swiftui/navigationsplitview))
- **Our layout classes decide density inside a column:** compact, medium, expanded and large, plus compact height, measured from the width by ForgeUI's `WorkspaceLayout`. They're ours, shared with Android and the web, and never called size classes. The two can disagree: an iPhone in landscape is wide but compact.
- **Components choose with `ViewThatFits`,** the first child that fits. ([ViewThatFits](https://developer.apple.com/documentation/swiftui/viewthatfits))
- **A container that changes keeps its children's state with `AnyLayout`** (`HStackLayout` or `VStackLayout`, at the accessibility sizes or a wider window), never an `if` that swaps two stacks. ([AnyLayout](https://developer.apple.com/documentation/swiftui/anylayout))
- **Write a `Layout` or a `Shape`** when stacks and grids can't place it (`FlowLayout`, `SplitLayout`), rather than measuring in a `GeometryReader`. A layout proposes sizes to its subviews and never lets one grow past its bounds. ([Layout](https://developer.apple.com/documentation/swiftui/layout), [Shape](https://developer.apple.com/documentation/swiftui/shape))
- **Read a size with `onGeometryChange`,** not a `GeometryReader` that takes over the layout; `containerRelativeFrame` sizes a view as a share of its container. ([onGeometryChange(for:of:action:)](https://developer.apple.com/documentation/swiftui/view/ongeometrychange(for:of:action:)), [containerRelativeFrame](https://developer.apple.com/documentation/swiftui/view/containerrelativeframe(_:alignment:)))
- **Bars pinned to an edge use `safeAreaBar`** (ForgeUI's `stickyBar`), which carries the scroll edge effect so content fades under them; `safeAreaInset` is for something transient, such as a banner. ([safeAreaBar(edge:alignment:spacing:content:)](https://developer.apple.com/documentation/swiftui/view/safeareabar(edge:alignment:spacing:content:)), [safeAreaInset(edge:alignment:spacing:content:)](https://developer.apple.com/documentation/swiftui/view/safeareainset(edge:alignment:spacing:content:)))
- **A scroll view's inset is `contentMargins`,** never padding inside it. ([contentMargins(_:_:for:)](https://developer.apple.com/documentation/swiftui/view/contentmargins(_:_:for:)))

## Lists
- **A list is a `List`** (or a `Form` for settings and editors), over `Identifiable` data, in `Section("…")`s. ([Displaying data in a list](https://developer.apple.com/tutorials/app-dev-training/displaying-data-in-a-list))
- **Rows are `Label`s and `LabeledContent`,** with `.swipeActions` or `.onDelete` and `.onMove` for row actions and `.listRowBackground(_:)` for a row's color. ([LabeledContent](https://developer.apple.com/documentation/swiftui/labeledcontent), [swipeActions](https://developer.apple.com/documentation/swiftui/view/swipeactions(edge:allowsfullswipe:content:)))
- **A row that opens something is `NavigationLink(value:)`,** which draws the system's chevron (UI-10). ([HIG: Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables))
- **Choosing one of a list is a `Picker`** with `.pickerStyle(.inline)` in the `List`: it draws the check and the selected trait. ([Picker](https://developer.apple.com/documentation/swiftui/picker))
- **Editing and selection take a writable `EditMode` binding,** never `.constant`, so the system can change it. ([List](https://developer.apple.com/documentation/swiftui/list), [EditMode](https://developer.apple.com/documentation/swiftui/editmode))
- **Context menus give a preview** of the item they act on. ([contextMenu(menuItems:preview:)](https://developer.apple.com/documentation/swiftui/view/contextmenu(menuitems:preview:)), [HIG: Context menus](https://developer.apple.com/design/human-interface-guidelines/context-menus))
- **An empty list shows `ContentUnavailableView`** (UI-22). ([ContentUnavailableView](https://developer.apple.com/documentation/swiftui/contentunavailableview))
- **A few rows in a card are a `RowsCard`;** in a Siri snippet, a widget or a Live Activity they're `CardRows`, its rows without the card, since the system draws the platter (UI-51).
- **Never stacks with dividers drawn by hand** (UI-51).

## Cards
SwiftUI has no card container; a card is a look on one of two native containers (UI-50, decision C1). Not building a container of our own is our rule.
- **A card that only shows something is a `GroupBox`** with the kit's style: `.groupBoxStyle(.card)`. ([GroupBoxStyle](https://developer.apple.com/documentation/swiftui/groupboxstyle))
- **A card that opens something is a `NavigationLink` or `Button`** with the kit's button style: `.buttonStyle(.card)`. It's the same idea as Apple's only card API, tvOS's [`CardButtonStyle`](https://developer.apple.com/documentation/swiftui/cardbuttonstyle): a tappable card is a button style. (Apple's is tvOS-only and a `PrimitiveButtonStyle`.)
- **A control inside a card that opens something sits beside the card's button, not in its label:** an overlay from outside, or an accessibility action. A button's label is its content, so a control inside it can't be reached on its own. ([Button](https://developer.apple.com/documentation/swiftui/button))
- **The edge and size come from the environment** (the kit's card options), set once on a container, not passed to each card: our own rule, modeled on `controlSize`. ([Environment values](https://developer.apple.com/documentation/swiftui/environmentvalues))
- **A card in a `List` row is plain content:** a `VStack` of a headline and `Label`s, with the row's color from `.listRowBackground`. ([Creating a card view](https://developer.apple.com/tutorials/app-dev-training/creating-a-card-view))
- **Variants are styles,** named for the look with a static short form: `extension GroupBoxStyle where Self == CardGroupBoxStyle { static var card: … }`, as Apple names `.bordered` and `.iconOnly`. ([LabelStyle](https://developer.apple.com/documentation/swiftui/labelstyle), [ButtonStyle](https://developer.apple.com/documentation/swiftui/buttonstyle))
- **Size and fill follow the environment** where Apple has a value for it: `controlSize` and `backgroundStyle`. ([controlSize](https://developer.apple.com/documentation/swiftui/view/controlsize(_:)), [backgroundStyle](https://developer.apple.com/documentation/swiftui/view/backgroundstyle(_:)))
- **Shapes inside a card are concentric** with it (`ConcentricRectangle`); the card style sets the container shape, so callers don't. ([ConcentricRectangle](https://developer.apple.com/documentation/swiftui/concentricrectangle), [containerShape(_:)](https://developer.apple.com/documentation/swiftui/view/containershape(_:)-3br47))
