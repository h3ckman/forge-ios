---
paths:
  - "{App,Gallery}/Sources/**/*.swift"
  - "Extensions/**/*.swift"
  - "Packages/{ForgeUI,ModelViewer,CaptureKit,LiveActivityShared}/Sources/**/*.swift"
---

# How we write SwiftUI navigation

**Status:** Current ([#245](https://github.com/h3ckman/forge-ios/issues/245), [#260](https://github.com/h3ckman/forge-ios/issues/260)) · **Updated:** 2026-12-16 · **Part of:** forge D-63; the research behind it is forge `docs/research/apple-tutorials.md`

Navigation, toolbars, search, sheets and editing: part of [`swiftui.md`](swiftui.md), the SwiftUI rulebook. Read its *How to use this page* first.

## Navigation
- **`NavigationStack` at a tab's root,** `NavigationSplitView` for two columns with a placeholder detail; the pushed view sets its own title. ([Creating a navigation hierarchy](https://developer.apple.com/tutorials/app-dev-training/creating-a-navigation-hierarchy))
- **Links are data-driven:** `NavigationLink(value:)` with `navigationDestination(for:)` at the stack's root; never `NavigationLink(destination:)` or `NavigationLink { … } label:`. Apple's tutorials teach destination links, and Apple doesn't deprecate them, so this is our rule (it gives deep links, restoration and the router), and a review catches it. ([navigationDestination(for:destination:)](https://developer.apple.com/documentation/swiftui/view/navigationdestination(for:destination:)))
- **A route is the model, a typed id or a route enum,** never a bare `String` or `Int`: a stack matches destinations by the pushed value's type, so a bare `String` route catches every string pushed in that stack. (`struct RuleRoute: Hashable { let number: Int }`, like `EntryRoute` and `SettingsPage`.) ([NavigationStack](https://developer.apple.com/documentation/swiftui/navigationstack))
- **Tabs hide with `.hidden(_:)`,** which keeps their state, and the selection is repaired when the size class changes. ([TabView](https://developer.apple.com/documentation/swiftui/tabview), [TabContent.hidden(_:)](https://developer.apple.com/documentation/swiftui/tabcontent/hidden(_:)))

## Toolbars
- **Semantic placements first:** `.cancellationAction`, `.confirmationAction`, `.primaryAction`, then `.topBarLeading` and `.topBarTrailing`. ([ToolbarItemPlacement](https://developer.apple.com/documentation/swiftui/toolbaritemplacement), [Create, update, and delete data](https://developer.apple.com/tutorials/develop-in-swift/create-update-and-delete-data))
- **Close and confirm are roles:** `Button(role: .close)` and `Button(role: .confirm)`, with no label of ours, so iOS draws the standard glyph and says the localized name. ([ButtonRole.close](https://developer.apple.com/documentation/swiftui/buttonrole/close), [ButtonRole.confirm](https://developer.apple.com/documentation/swiftui/buttonrole/confirm))
- **Less important actions go in iOS's overflow:** `ToolbarItemGroup(placement: .secondaryAction)` or `ToolbarOverflowMenu`, never a `Menu("More")` of ours, which iOS would put beside its own. A view-options menu (Browse's View) is a menu of its own and stays. ([secondaryAction](https://developer.apple.com/documentation/swiftui/toolbaritemplacement/secondaryaction), [toolbarOverflowMenu(content:)](https://developer.apple.com/documentation/swiftui/view/toolbaroverflowmenu(content:)), [HIG: Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars))
- **One prominent action,** on the trailing side, with `.glassProminent`; `ToolbarSpacer` between groups, and a few groups at most. ([ToolbarSpacer](https://developer.apple.com/documentation/swiftui/toolbarspacer), [HIG: Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars))
- **A custom title uses the title placements** (`.title`, `.largeTitle`, `.subtitle`), not `.principal`. ([ToolbarItemPlacement.title](https://developer.apple.com/documentation/swiftui/toolbaritemplacement/title))
- **Bars hide with `toolbarVisibility(_:for:)`.** ([toolbarVisibility(_:for:)](https://developer.apple.com/documentation/swiftui/view/toolbarvisibility(_:for:)))

## Search
- **`.searchable` goes on the `TabView`,** with the search-role tab holding a `NavigationStack` and ForgeUI's `searchTabInOwnCircle()`. Pages in the search tab don't add a second `.searchable`; other tabs never get the field. ([TabRole.search](https://developer.apple.com/documentation/swiftui/tabrole/search), [tabViewSearchActivation(_:)](https://developer.apple.com/documentation/swiftui/view/tabviewsearchactivation(_:)))
- **The circle is the HIG's button appearance for search as a tab:** it focuses the field at once (UI-11). ([HIG: Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields))
- **Scopes, tokens and suggestions are the system's:** `searchScopes`, `searchable(text:tokens:)`, `searchSuggestions`; no results is `ContentUnavailableView.search`. ([ContentUnavailableView](https://developer.apple.com/documentation/swiftui/contentunavailableview))

## Sheets and presentation
- **A sheet is its own view:** it owns its stack, its title and its close and confirm buttons, and dismisses with `@Environment(\.dismiss)`. The presenter owns whether it's shown and the data it's given. Tasks use the kit's `TaskSheet` (UI-16). ([Updating app data](https://developer.apple.com/tutorials/app-dev-training/updating-app-data), [ButtonRole.close](https://developer.apple.com/documentation/swiftui/buttonrole/close))
- **A sheet's X:** where it goes and how it's written is UI-16. ([HIG: Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets))
- **An optional model drives its sheet or alert:** `.sheet(item:)` and `.alert(_:item:)`, never a hand-made `Binding(get:set:)`. Confirmation dialogs, which have no `item:` form, take a `@State` Bool with `presenting:` the model they act on. ([sheet(item:onDismiss:content:)](https://developer.apple.com/documentation/swiftui/view/sheet(item:ondismiss:content:)), [alert(_:item:actions:message:)](https://developer.apple.com/documentation/swiftui/view/alert(_:item:actions:message:)), [confirmationDialog(_:isPresented:titleVisibility:presenting:actions:message:)](https://developer.apple.com/documentation/swiftui/view/confirmationdialog(_:ispresented:titlevisibility:presenting:actions:message:)))
- **Errors that need an answer use `.alert(error:)`** with a `LocalizedError`. ([alert(error:actions:message:)](https://developer.apple.com/documentation/swiftui/view/alert(error:actions:message:)))
- **Swiping a sheet away is allowed,** and asks with `dismissalConfirmationDialog` while there are changes. `.interactiveDismissDisabled()` only while saving, or for a first launch that must end with its button. ([dismissalConfirmationDialog](https://developer.apple.com/documentation/swiftui/view/dismissalconfirmationdialog(_:shouldpresent:actions:)), [HIG: Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets))
- **A resizable sheet shows its grabber.** ([HIG: Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets))
- **A confirmation dialog is anchored to the button that started it,** destructive action first; it adds Cancel itself (UI-21). ([HIG: Action sheets](https://developer.apple.com/design/human-interface-guidelines/action-sheets))
- **Popovers become sheets in compact views:** let `.popover` adapt; never keep a popover on iPhone. Over a sheet, push inside it (UI-15) or use a `Menu`. ([HIG: Popovers](https://developer.apple.com/design/human-interface-guidelines/popovers))
- **An inspector is `.inspector`,** which becomes a sheet in a compact size class; a sheet's size on iPad is `presentationSizing`. ([inspector(isPresented:content:)](https://developer.apple.com/documentation/swiftui/view/inspector(ispresented:content:)), [presentationSizing(_:)](https://developer.apple.com/documentation/swiftui/view/presentationsizing(_:)))
- **The camera and editors are a `fullScreenCover`** with their own stack, zooming from their source (`navigationTransition(.zoom)`), closing with an X; the tab bar hides only under such a modal (UI-7). ([fullScreenCover(isPresented:onDismiss:content:)](https://developer.apple.com/documentation/swiftui/view/fullscreencover(ispresented:ondismiss:content:)), [HIG: Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars))
- **Tips are TipKit:** `popoverTip` on the control it teaches, `TipGroup(.ordered)` for one at a time, `.tipViewStyle` for the look (UI-27). ([TipKit](https://developer.apple.com/documentation/tipkit), [popoverTip(_:arrowEdge:action:)](https://developer.apple.com/documentation/swiftui/view/popovertip(_:arrowedge:action:)), [HIG: Offering help](https://developer.apple.com/design/human-interface-guidelines/offering-help))
- See [Modal presentations](https://developer.apple.com/documentation/swiftui/modal-presentations) for the rest.

## Editing
- **An editor is a `Form`** with `Section`s; it adapts its controls to the platform. ([Form](https://developer.apple.com/documentation/swiftui/form))
- **Edit a copy and commit on Done,** so Cancel leaves the original untouched. ([Passing data with bindings](https://developer.apple.com/tutorials/app-dev-training/passing-data-with-bindings))
- **System inputs before anything custom:** `TextField(value:format:)`, `Stepper`, `Slider`, `Picker`, `Toggle`, and `LabeledContent` for a title beside a control. A model property bridges types for a control (`lengthAsDouble` for a `Slider`). ([TextField](https://developer.apple.com/documentation/swiftui/textfield), [LabeledContent](https://developer.apple.com/documentation/swiftui/labeledcontent))
- **A picker of a model's options** is its own view with a `@Binding`, `.pickerStyle(.navigationLink)` where the list is long.
