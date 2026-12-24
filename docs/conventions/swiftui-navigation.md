---
paths:
  - "{App,Gallery}/Sources/**/*.swift"
  - "Extensions/**/*.swift"
  - "Packages/{ForgeUI,ModelViewer,CaptureKit,LiveActivityShared}/Sources/**/*.swift"
---

# How we write SwiftUI navigation

**Status:** Current ([#245](https://github.com/h3ckman/forge-ios/issues/245), [#260](https://github.com/h3ckman/forge-ios/issues/260), [#310](https://github.com/h3ckman/forge-ios/issues/310), [h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439)) · **Updated:** 2026-12-24 · **Part of:** forge D-63; the research behind it is forge `docs/research/apple-tutorials.md`

Navigation, toolbars, search, sheets and editing, SWIFTUI-40–62: part of [`swiftui.md`](swiftui.md), the SwiftUI rulebook. Read its [*How to use this page*](reference/swiftui.md#how-to-use-this-page) first. Each rule's examples, reasons and Apple sources are in [`reference/swiftui-navigation.md`](reference/swiftui-navigation.md), under its number.

## Navigation

### 40. `NavigationStack` at a tab's root
`NavigationSplitView` for two columns with a placeholder detail; the pushed view sets its own title. [More](reference/swiftui-navigation.md#swiftui-40)
**Check:** Review.

### 41. Links are data-driven
`NavigationLink(value:)` with `navigationDestination(for:)` at the stack's root; never `NavigationLink(destination:)` or `NavigationLink { … } label:`. [More](reference/swiftui-navigation.md#swiftui-41)
**Check:** Review: `git grep -n -E 'NavigationLink\(destination:|NavigationLink *\{' -- '*.swift'`, and any `NavigationLink("…") { … }` without `value:`.

### 42. A route is the model, a typed id or a route enum
Never a bare `String` or `Int`, which catches every value of that type pushed in the stack. [More](reference/swiftui-navigation.md#swiftui-42)
**Check:** Review: `navigationDestination(for: String.self` or `Int.self`.

### 43. Tabs hide with `.hidden(_:)`
Which keeps their state, and the selection is repaired when the size class changes. [More](reference/swiftui-navigation.md#swiftui-43)
**Check:** Review.

## Toolbars
Bars hide with `toolbarVisibility(_:for:)` (SWIFTUI-17's table).

### 44. Semantic placements first
`.cancellationAction`, `.confirmationAction`, `.primaryAction`, then `.topBarLeading` and `.topBarTrailing`. [More](reference/swiftui-navigation.md#swiftui-44)
**Check:** Review.

### 45. Close and confirm are roles
`Button(role: .close)` and `Button(role: .confirm)`, with no label of ours, so iOS draws the standard glyph and says the localized name. [More](reference/swiftui-navigation.md#swiftui-45)
**Check:** Review: a toolbar button drawing `xmark` or `checkmark` itself.

### 46. Less important actions go in iOS's overflow
`ToolbarItemGroup(placement: .secondaryAction)` or `ToolbarOverflowMenu`, never a `Menu("More")` of ours; a view-options menu stays a menu of its own. [More](reference/swiftui-navigation.md#swiftui-46)
**Check:** Review.

### 47. One prominent action
On the trailing side, with `.glassProminent`; `ToolbarSpacer` between groups, and a few groups at most. [More](reference/swiftui-navigation.md#swiftui-47)
**Check:** Review.

### 48. A custom title uses the title placements
(`.title`, `.largeTitle`, `.subtitle`), not `.principal`. [More](reference/swiftui-navigation.md#swiftui-48)
**Check:** Review: `git grep -n '\.principal' -- '*.swift'`.

## Search
Where search sits and how it looks (its own tab in its own circle, focusing the field at once; scopes, tokens and suggestions from the system): [UI-11](ui-structure.md#11-search).

### 49. One global search field, in one place by size class
On the TabView at compact width (ForgeUI's `searchTabInOwnCircle()`), in the Search page's drawer at regular width, never both; a page's own inline filter is `.navigationBarDrawer`, never a toolbar magnifier. [More](reference/swiftui-navigation.md#swiftui-49)
**Check:** Review: `git grep -n '\.searchable' -- '*.swift'`.

### 50. No results is `ContentUnavailableView.search`
Scopes, tokens and suggestions are `searchScopes`, `searchable(text:tokens:)` and `searchSuggestions`. [More](reference/swiftui-navigation.md#swiftui-50)
**Check:** Review.

## Sheets and presentation
Where a sheet's X goes and how it's written, or whether it has one: [UI-16](ui-presentation.md#16-the-sheets-top-bar).

### 51. A sheet is its own view
It owns its stack, title and close and confirm buttons and dismisses with `@Environment(\.dismiss)`; the presenter owns whether it's shown and its data; tasks use `TaskSheet` (UI-16). [More](reference/swiftui-navigation.md#swiftui-51)
**Check:** Review: a sheet's content built inline in its presenter.

### 52. An optional model drives its sheet or alert
`.sheet(item:)` and `.alert(_:item:)`, never a hand-made `Binding(get:set:)`; a confirmation dialog takes a `@State` Bool with `presenting:` its model. [More](reference/swiftui-navigation.md#swiftui-52)
**Check:** Review: `git grep -n 'Binding(get:' -- '*.swift'`.

### 53. Errors that need an answer use `.alert(error:)`
With a `LocalizedError`. [More](reference/swiftui-navigation.md#swiftui-53)
**Check:** Review.

### 54. Swiping a sheet away is allowed
It asks with `dismissalConfirmationDialog` while there are changes; `.interactiveDismissDisabled()` only while saving or for a first launch that must end with its button. [More](reference/swiftui-navigation.md#swiftui-54)
**Check:** Review: `git grep -n interactiveDismissDisabled -- '*.swift'`.

### 55. A resizable sheet shows its grabber
[More](reference/swiftui-navigation.md#swiftui-55)
**Check:** Review.

### 56. A confirmation dialog is anchored to the button that started it
Destructive action first; it adds Cancel itself (UI-21). [More](reference/swiftui-navigation.md#swiftui-56)
**Check:** Review.

### 57. Popovers become sheets in compact views
Let `.popover` adapt, never keep a popover on iPhone; over a sheet, push inside it (UI-15) or use a `Menu`. [More](reference/swiftui-navigation.md#swiftui-57)
**Check:** Review: `presentationCompactAdaptation(.popover)`.

### 58. An inspector is `.inspector`
Which becomes a sheet in a compact size class; a sheet's size on iPad is `presentationSizing`. [More](reference/swiftui-navigation.md#swiftui-58)
**Check:** Review.

### 59. The camera and editors are a `fullScreenCover`
With their own stack, zooming from their source, closing with an X; the tab bar hides only under such a modal (UI-7). [More](reference/swiftui-navigation.md#swiftui-59)
**Check:** Review.

### 60. Tips are TipKit
`popoverTip` on the control it teaches, `TipGroup(.ordered)` for one at a time, `.tipViewStyle` for the look (UI-27). [More](reference/swiftui-navigation.md#swiftui-60)
**Check:** Review.

## Editing

### 61. An editor is a `Form` that edits a copy
With `Section`s, editing a copy committed on Done, so Cancel leaves the original untouched. [More](reference/swiftui-navigation.md#swiftui-61)
**Check:** Review: an editor that writes to the original before Done.

### 62. System inputs before anything custom
`TextField(value:format:)`, `Stepper`, `Slider`, `Picker`, `Toggle` and `LabeledContent` before any control of ours; a model property bridges types for a control. [More](reference/swiftui-navigation.md#swiftui-62)
**Check:** Review.
