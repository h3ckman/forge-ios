# How we lay out SwiftUI: the reference

**Status:** Current · **Updated:** 2026-12-24 · [h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439)

The examples, reasons and Apple sources behind the rules in [`swiftui-layout.md`](../swiftui-layout.md), one heading per rule that has more to say. The rules, their numbers and their checks live only there.

## Cards
SwiftUI has no card container. What a card is, the two native containers it's a look on, its edge and size from the environment, and a card in a `List` row: [UI-50](../ui-presentation.md#50-cards) (decision C1). A tappable card as a button style is the same idea as Apple's only card API, tvOS's [`CardButtonStyle`](https://developer.apple.com/documentation/swiftui/cardbuttonstyle) (tvOS-only, and a `PrimitiveButtonStyle`). These rules say how it's written.

## SWIFTUI-18
**`.leading` and `.trailing`, never left and right** ([the rule](../swiftui-layout.md#18-leading-and-trailing-never-left-and-right))

So layouts mirror for right-to-left languages. `Spacer()` pushes groups apart. ([Using stacks to arrange views](https://developer.apple.com/tutorials/app-dev-training/using-stacks-to-arrange-views))

## SWIFTUI-22
**Grids adapt** ([the rule](../swiftui-layout.md#22-grids-adapt))

`LazyVGrid` with `GridItem(.adaptive(minimum:))` reflows by width. It reflows at the largest text sizes only when the minimum scales too: a `@ScaledMetric`, or doubled at the accessibility sizes (UI-44). ([LazyVGrid](https://developer.apple.com/documentation/swiftui/lazyvgrid), [ScaledMetric](https://developer.apple.com/documentation/swiftui/scaledmetric))

## SWIFTUI-23
**Structure switches on the size class; density on `WorkspaceLayout`** ([the rule](../swiftui-layout.md#23-structure-switches-on-the-size-class-density-on-workspacelayout))

`NavigationSplitView` and `.inspector` already switch on the size class; our layout classes come from ForgeUI's `WorkspaceLayout`, measured from the width. The two can disagree: an iPhone in landscape is wide but compact. ([HIG: Layout](https://developer.apple.com/design/human-interface-guidelines/layout), [NavigationSplitView](https://developer.apple.com/documentation/swiftui/navigationsplitview))

## SWIFTUI-24
**Components choose with `ViewThatFits`** ([the rule](../swiftui-layout.md#24-components-choose-with-viewthatfits))

The first child that fits. ([ViewThatFits](https://developer.apple.com/documentation/swiftui/viewthatfits))

## SWIFTUI-25
**A container that changes keeps its children's state with `AnyLayout`** ([the rule](../swiftui-layout.md#25-a-container-that-changes-keeps-its-childrens-state-with-anylayout))

(`HStackLayout` or `VStackLayout`, at the accessibility sizes or a wider window), never an `if` that swaps two stacks. ([AnyLayout](https://developer.apple.com/documentation/swiftui/anylayout))

## SWIFTUI-26
**Write a `Layout` or a `Shape` when stacks and grids can't place it** ([the rule](../swiftui-layout.md#26-write-a-layout-or-a-shape-when-stacks-and-grids-cant-place-it))

(`FlowLayout`, `SplitLayout`), rather than measuring in a `GeometryReader`. A layout proposes sizes to its subviews and never lets one grow past its bounds. ([Layout](https://developer.apple.com/documentation/swiftui/layout), [Shape](https://developer.apple.com/documentation/swiftui/shape))

## SWIFTUI-27
**Read a size with `onGeometryChange`** ([the rule](../swiftui-layout.md#27-read-a-size-with-ongeometrychange))

Not a `GeometryReader` that takes over the layout; `containerRelativeFrame` sizes a view as a share of its container. ([onGeometryChange(for:of:action:)](https://developer.apple.com/documentation/swiftui/view/ongeometrychange(for:of:action:)), [containerRelativeFrame](https://developer.apple.com/documentation/swiftui/view/containerrelativeframe(_:alignment:)))

## SWIFTUI-28
**Bars pinned to an edge use `stickyBar`** ([the rule](../swiftui-layout.md#28-bars-pinned-to-an-edge-use-stickybar))

ForgeUI's `stickyBar`: at the bottom Apple's `safeAreaBar`, whose scroll edge effect fades the content under it; at the top a `safeAreaInset` with the bar material behind it once the page is under it, which goes down with a page pulled past its top (`PinnedBarTests`). Where the page is several scroll views side by side, each takes `.stickyBarColumn()`: the material shows once any of them is under the bar, which stays put when one is pulled (`LibraryColumnsTests`). Under a large title `safeAreaBar` counts the title's folding twice (iOS 27.2): the page runs ahead of the finger and the title flickers ([h3ckman/forge-ios#412](https://github.com/h3ckman/forge-ios/issues/412); `PinnedBarUITests` checks it). A bare `safeAreaInset` is for something transient, such as a banner. ([safeAreaBar(edge:alignment:spacing:content:)](https://developer.apple.com/documentation/swiftui/view/safeareabar(edge:alignment:spacing:content:)), [safeAreaInset(edge:alignment:spacing:content:)](https://developer.apple.com/documentation/swiftui/view/safeareainset(edge:alignment:spacing:content:)))

## SWIFTUI-29
**A scroll view's inset is `contentMargins`** ([the rule](../swiftui-layout.md#29-a-scroll-views-inset-is-contentmargins))

Never padding inside it. ([contentMargins(_:_:for:)](https://developer.apple.com/documentation/swiftui/view/contentmargins(_:_:for:)))

## SWIFTUI-30
**A list's data is `Identifiable`, its sections titled** ([the rule](../swiftui-layout.md#30-a-lists-data-is-identifiable-its-sections-titled))

A `List` (or a `Form` for settings and editors) over `Identifiable` data, in `Section("…")`s. ([Displaying data in a list](https://developer.apple.com/tutorials/app-dev-training/displaying-data-in-a-list))

## SWIFTUI-31
**Row actions and colors are the list's** ([the rule](../swiftui-layout.md#31-row-actions-and-colors-are-the-lists))

Rows are `Label`s and `LabeledContent`, with `.swipeActions` or `.onDelete` and `.onMove` for row actions and `.listRowBackground(_:)` for a row's color. ([LabeledContent](https://developer.apple.com/documentation/swiftui/labeledcontent), [swipeActions](https://developer.apple.com/documentation/swiftui/view/swipeactions(edge:allowsfullswipe:content:)))

## SWIFTUI-32
**A row that opens something is `NavigationLink(value:)`** ([the rule](../swiftui-layout.md#32-a-row-that-opens-something-is-navigationlinkvalue))

Which draws the system's chevron (UI-10). ([HIG: Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables))

## SWIFTUI-33
**Choosing one of a list is a `Picker`** ([the rule](../swiftui-layout.md#33-choosing-one-of-a-list-is-a-picker))

With `.pickerStyle(.inline)` in the `List`: it draws the check and the selected trait. ([Picker](https://developer.apple.com/documentation/swiftui/picker))

## SWIFTUI-34
**Editing and selection take a writable `EditMode` binding** ([the rule](../swiftui-layout.md#34-editing-and-selection-take-a-writable-editmode-binding))

Never `.constant`, so the system can change it. ([List](https://developer.apple.com/documentation/swiftui/list), [EditMode](https://developer.apple.com/documentation/swiftui/editmode))

## SWIFTUI-35
**Context menus give a preview** ([the rule](../swiftui-layout.md#35-context-menus-give-a-preview))

Of the item they act on. ([contextMenu(menuItems:preview:)](https://developer.apple.com/documentation/swiftui/view/contextmenu(menuitems:preview:)), [HIG: Context menus](https://developer.apple.com/design/human-interface-guidelines/context-menus))

## SWIFTUI-36
**A control inside a card that opens something sits beside the card's button, not in its label** ([the rule](../swiftui-layout.md#36-a-control-inside-a-card-that-opens-something-sits-beside-the-cards-button-not-in-its-label))

An overlay from outside, or an accessibility action. A button's label is its content, so a control inside it can't be reached on its own. ([Button](https://developer.apple.com/documentation/swiftui/button))

## SWIFTUI-37
**Card variants are styles, sized and filled by the environment** ([the rule](../swiftui-layout.md#37-card-variants-are-styles-sized-and-filled-by-the-environment))

Named for the look with a static short form (`extension GroupBoxStyle where Self == CardGroupBoxStyle { static var card: … }`), as Apple names `.bordered` and `.iconOnly`. Size and fill follow `controlSize` and `backgroundStyle` where Apple has a value for it; the kit's card options carry the rest, set once on a container (our own rule, modeled on `controlSize`). ([LabelStyle](https://developer.apple.com/documentation/swiftui/labelstyle), [ButtonStyle](https://developer.apple.com/documentation/swiftui/buttonstyle), [controlSize](https://developer.apple.com/documentation/swiftui/view/controlsize(_:)), [backgroundStyle](https://developer.apple.com/documentation/swiftui/view/backgroundstyle(_:)))

## SWIFTUI-38
**A card in a `List` row is a `VStack`** ([the rule](../swiftui-layout.md#38-a-card-in-a-list-row-is-a-vstack))

Of a headline and `Label`s, with no card style: the row is the card. ([Creating a card view](https://developer.apple.com/tutorials/app-dev-training/creating-a-card-view))

## SWIFTUI-39
**Shapes inside a card are concentric** ([the rule](../swiftui-layout.md#39-shapes-inside-a-card-are-concentric))

With it (`ConcentricRectangle`); the card style sets the container shape, so callers don't. ([ConcentricRectangle](https://developer.apple.com/documentation/swiftui/concentricrectangle), [containerShape(_:)](https://developer.apple.com/documentation/swiftui/view/containershape(_:)-3br47))
