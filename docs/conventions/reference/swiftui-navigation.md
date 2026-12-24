# How we write SwiftUI navigation: the reference

**Status:** Current · **Updated:** 2026-12-24 · [h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439)

The examples, reasons and Apple sources behind the rules in [`swiftui-navigation.md`](../swiftui-navigation.md), one heading per rule that has more to say. The rules, their numbers and their checks live only there.

## Sheets and presentation
Where a sheet's X goes and how it's written, or whether it has one: [UI-16](../ui-presentation.md#16-the-sheets-top-bar). The rest of Apple's API: [Modal presentations](https://developer.apple.com/documentation/swiftui/modal-presentations).

## SWIFTUI-40
**`NavigationStack` at a tab's root** ([the rule](../swiftui-navigation.md#40-navigationstack-at-a-tabs-root))

`NavigationSplitView` for two columns with a placeholder detail; the pushed view sets its own title. ([Creating a navigation hierarchy](https://developer.apple.com/tutorials/app-dev-training/creating-a-navigation-hierarchy))

## SWIFTUI-41
**Links are data-driven** ([the rule](../swiftui-navigation.md#41-links-are-data-driven))

`NavigationLink(value:)` with `navigationDestination(for:)` at the stack's root; never `NavigationLink(destination:)` or `NavigationLink { … } label:`. Apple's tutorials teach destination links, and Apple deprecates only the forms that take a view (in iOS 27.3 in its docs; soft-deprecated in the iOS 27.2 SDK), not the closure forms, so this is our rule: it gives deep links, restoration and the router. ([navigationDestination(for:destination:)](https://developer.apple.com/documentation/swiftui/view/navigationdestination(for:destination:)))

## SWIFTUI-42
**A route is the model, a typed id or a route enum** ([the rule](../swiftui-navigation.md#42-a-route-is-the-model-a-typed-id-or-a-route-enum))

Never a bare `String` or `Int`: a stack matches destinations by the pushed value's type, so a bare `String` route catches every string pushed in that stack. (`struct RuleRoute: Hashable { let number: Int }`, like `EntryRoute` and `SettingsPage`.) ([NavigationStack](https://developer.apple.com/documentation/swiftui/navigationstack))

## SWIFTUI-43
**Tabs hide with `.hidden(_:)`** ([the rule](../swiftui-navigation.md#43-tabs-hide-with-hidden_))

Which keeps their state, and the selection is repaired when the size class changes. ([TabView](https://developer.apple.com/documentation/swiftui/tabview), [TabContent.hidden(_:)](https://developer.apple.com/documentation/swiftui/tabcontent/hidden(_:)))

## SWIFTUI-44
**Semantic placements first** ([the rule](../swiftui-navigation.md#44-semantic-placements-first))

`.cancellationAction`, `.confirmationAction`, `.primaryAction`, then `.topBarLeading` and `.topBarTrailing`. ([ToolbarItemPlacement](https://developer.apple.com/documentation/swiftui/toolbaritemplacement), [Create, update, and delete data](https://developer.apple.com/tutorials/develop-in-swift/create-update-and-delete-data))

## SWIFTUI-45
**Close and confirm are roles** ([the rule](../swiftui-navigation.md#45-close-and-confirm-are-roles))

`Button(role: .close)` and `Button(role: .confirm)`, with no label of ours, so iOS draws the standard glyph and says the localized name. ([ButtonRole.close](https://developer.apple.com/documentation/swiftui/buttonrole/close), [ButtonRole.confirm](https://developer.apple.com/documentation/swiftui/buttonrole/confirm))

## SWIFTUI-46
**Less important actions go in iOS's overflow** ([the rule](../swiftui-navigation.md#46-less-important-actions-go-in-ioss-overflow))

`ToolbarItemGroup(placement: .secondaryAction)` or `ToolbarOverflowMenu`, never a `Menu("More")` of ours, which iOS would put beside its own. A view-options menu (Browse's View) is a menu of its own and stays. ([secondaryAction](https://developer.apple.com/documentation/swiftui/toolbaritemplacement/secondaryaction), [toolbarOverflowMenu(content:)](https://developer.apple.com/documentation/swiftui/view/toolbaroverflowmenu(content:)), [HIG: Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars))

## SWIFTUI-47
**One prominent action** ([the rule](../swiftui-navigation.md#47-one-prominent-action))

On the trailing side, with `.glassProminent`; `ToolbarSpacer` between groups, and a few groups at most. ([ToolbarSpacer](https://developer.apple.com/documentation/swiftui/toolbarspacer), [HIG: Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars))

## SWIFTUI-48
**A custom title uses the title placements** ([the rule](../swiftui-navigation.md#48-a-custom-title-uses-the-title-placements))

(`.title`, `.largeTitle`, `.subtitle`), not `.principal`. ([ToolbarItemPlacement.title](https://developer.apple.com/documentation/swiftui/toolbaritemplacement/title))

## SWIFTUI-49
**One global search field, in one place by size class** ([the rule](../swiftui-navigation.md#49-one-global-search-field-in-one-place-by-size-class))

The global search field: on the TabView at compact width, in the Search page's drawer at regular width, never both. A page may add an inline filter for its own content (`.navigationBarDrawer`), never a toolbar magnifier. At compact width the search-role tab holds a `NavigationStack` and ForgeUI's `searchTabInOwnCircle()` turns it into the field. ([TabRole.search](https://developer.apple.com/documentation/swiftui/tabrole/search), [tabViewSearchActivation(_:)](https://developer.apple.com/documentation/swiftui/view/tabviewsearchactivation(_:)), [searchable(text:placement:prompt:)](https://developer.apple.com/documentation/swiftui/view/searchable(text:placement:prompt:)-18a8f), [HIG: Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields))

## SWIFTUI-50
**No results is `ContentUnavailableView.search`** ([the rule](../swiftui-navigation.md#50-no-results-is-contentunavailableviewsearch))

Scopes, tokens and suggestions are `searchScopes`, `searchable(text:tokens:)` and `searchSuggestions`. ([ContentUnavailableView](https://developer.apple.com/documentation/swiftui/contentunavailableview))

## SWIFTUI-51
**A sheet is its own view** ([the rule](../swiftui-navigation.md#51-a-sheet-is-its-own-view))

It owns its stack, its title and its close and confirm buttons, and dismisses with `@Environment(\.dismiss)`. The presenter owns whether it's shown and the data it's given. Tasks use the kit's `TaskSheet` (UI-16). ([Updating app data](https://developer.apple.com/tutorials/app-dev-training/updating-app-data), [ButtonRole.close](https://developer.apple.com/documentation/swiftui/buttonrole/close))

## SWIFTUI-52
**An optional model drives its sheet or alert** ([the rule](../swiftui-navigation.md#52-an-optional-model-drives-its-sheet-or-alert))

`.sheet(item:)` and `.alert(_:item:)`, never a hand-made `Binding(get:set:)`. Confirmation dialogs, which have no `item:` form, take a `@State` Bool with `presenting:` the model they act on. ([Create, update, and delete data](https://developer.apple.com/tutorials/develop-in-swift/create-update-and-delete-data), [sheet(item:onDismiss:content:)](https://developer.apple.com/documentation/swiftui/view/sheet(item:ondismiss:content:)), [alert(_:item:actions:message:)](https://developer.apple.com/documentation/swiftui/view/alert(_:item:actions:message:)), [confirmationDialog(_:isPresented:titleVisibility:presenting:actions:message:)](https://developer.apple.com/documentation/swiftui/view/confirmationdialog(_:ispresented:titlevisibility:presenting:actions:message:)))

## SWIFTUI-53
**Errors that need an answer use `.alert(error:)`** ([the rule](../swiftui-navigation.md#53-errors-that-need-an-answer-use-alerterror))

With a `LocalizedError`. ([alert(error:actions:message:)](https://developer.apple.com/documentation/swiftui/view/alert(error:actions:message:)))

## SWIFTUI-54
**Swiping a sheet away is allowed** ([the rule](../swiftui-navigation.md#54-swiping-a-sheet-away-is-allowed))

It asks with `dismissalConfirmationDialog` while there are changes. `.interactiveDismissDisabled()` only while saving, or for a first launch that must end with its button. ([dismissalConfirmationDialog](https://developer.apple.com/documentation/swiftui/view/dismissalconfirmationdialog(_:shouldpresent:actions:)), [HIG: Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets))

## SWIFTUI-55
**A resizable sheet shows its grabber** ([the rule](../swiftui-navigation.md#55-a-resizable-sheet-shows-its-grabber))

([HIG: Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets))

## SWIFTUI-56
**A confirmation dialog is anchored to the button that started it** ([the rule](../swiftui-navigation.md#56-a-confirmation-dialog-is-anchored-to-the-button-that-started-it))

Destructive action first; it adds Cancel itself (UI-21). ([HIG: Action sheets](https://developer.apple.com/design/human-interface-guidelines/action-sheets))

## SWIFTUI-57
**Popovers become sheets in compact views** ([the rule](../swiftui-navigation.md#57-popovers-become-sheets-in-compact-views))

Let `.popover` adapt; never keep a popover on iPhone. Over a sheet, push inside it (UI-15) or use a `Menu`. ([HIG: Popovers](https://developer.apple.com/design/human-interface-guidelines/popovers))

## SWIFTUI-58
**An inspector is `.inspector`** ([the rule](../swiftui-navigation.md#58-an-inspector-is-inspector))

Which becomes a sheet in a compact size class; a sheet's size on iPad is `presentationSizing`. ([inspector(isPresented:content:)](https://developer.apple.com/documentation/swiftui/view/inspector(ispresented:content:)), [presentationSizing(_:)](https://developer.apple.com/documentation/swiftui/view/presentationsizing(_:)))

## SWIFTUI-59
**The camera and editors are a `fullScreenCover`** ([the rule](../swiftui-navigation.md#59-the-camera-and-editors-are-a-fullscreencover))

With their own stack, zooming from their source (`navigationTransition(.zoom)`), closing with an X; the tab bar hides only under such a modal (UI-7). ([fullScreenCover(isPresented:onDismiss:content:)](https://developer.apple.com/documentation/swiftui/view/fullscreencover(ispresented:ondismiss:content:)), [HIG: Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars))

## SWIFTUI-60
**Tips are TipKit** ([the rule](../swiftui-navigation.md#60-tips-are-tipkit))

`popoverTip` on the control it teaches, `TipGroup(.ordered)` for one at a time, `.tipViewStyle` for the look (UI-27). ([TipKit](https://developer.apple.com/documentation/tipkit), [popoverTip(_:arrowEdge:action:)](https://developer.apple.com/documentation/swiftui/view/popovertip(_:arrowedge:action:)), [HIG: Offering help](https://developer.apple.com/design/human-interface-guidelines/offering-help))

## SWIFTUI-61
**An editor is a `Form` that edits a copy** ([the rule](../swiftui-navigation.md#61-an-editor-is-a-form-that-edits-a-copy))

With `Section`s; it adapts its controls to the platform. Edit a copy and commit on Done, so Cancel leaves the original untouched. ([Form](https://developer.apple.com/documentation/swiftui/form), [Passing data with bindings](https://developer.apple.com/tutorials/app-dev-training/passing-data-with-bindings))

## SWIFTUI-62
**System inputs before anything custom** ([the rule](../swiftui-navigation.md#62-system-inputs-before-anything-custom))

`TextField(value:format:)`, `Stepper`, `Slider`, `Picker`, `Toggle`, and `LabeledContent` for a title beside a control. A model property bridges types for a control (`lengthAsDouble` for a `Slider`). A picker of a model's options is its own view with a `@Binding`, `.pickerStyle(.navigationLink)` where the list is long. ([TextField](https://developer.apple.com/documentation/swiftui/textfield), [LabeledContent](https://developer.apple.com/documentation/swiftui/labeledcontent))
