# How we write SwiftUI

**Status:** Current (Phase 0c, [forge-ios#245](https://github.com/h3ckman/forge-ios/issues/245); review fixes [#265](https://github.com/h3ckman/forge-ios/issues/265)) · **Updated:** 2026-12-15 · **Part of:** forge `docs/plans/ui-overhaul/phase-0/conventions.md`; the research behind it is forge `docs/research/apple-tutorials.md`, and the review it was checked against is [forge-ios#260](https://github.com/h3ckman/forge-ios/issues/260)

The conventions Apple teaches, written in today's APIs, as short rules with the Apple page behind each one. Where a line is our own choice and Apple has no rule for it, it says so. ForgeUI and the Gallery follow them once Phase 0c is done; the app's own screens catch up in Phase 1 (decision C8).

## How to use this page
- Read it before UI work, with [`ui-rules.md`](ui-rules.md): the rules say what people see; this page says how the SwiftUI is written.
- Read this page as the rules are read ([`ui-rules.md`](ui-rules.md) rule 52): how a thing is built is exact; a look where Apple is loose is chosen within what Apple's current apps do, with the example named.
- When a rule here and a tutorial disagree on a spelling, this page and Apple's API documentation win: the tutorials lag the SDK.
- Apple's references are listed at the end. Develop in Swift is the current tutorial; App Dev Training is for its patterns; the old Landmarks *tutorial* (Introducing SwiftUI) is history only, while the current Landmarks *sample* teaches Liquid Glass.

## Files and previews
- **One type per file,** named after it; views end in `View`. Extensions go in `Type+Purpose.swift` (`Project+Sample.swift`). ([Navigating the sample project](https://developer.apple.com/tutorials/app-dev-training/navigating-the-sample-project))
- **Sample data is a static on the model** (`static let sampleData`), immutable (`let`, never `static var`), and kept out of what the shipped app reads.
- **Every app view has a `#Preview`.** A binding comes from `@Previewable @State`; a pushed view's preview wraps it in a `NavigationStack`. A kit view's preview is its Gallery entry, which shows every variant at every layout class, so `#Preview` is optional in ForgeUI. ([Previews in Xcode](https://developer.apple.com/documentation/swiftui/previews-in-xcode))
- **Sample stores come from a `PreviewModifier`** exposed as a trait (`#Preview(traits: .sampleLibrary)`), with in-memory stores, never the real iCloud folder or the app's own defaults. The Gallery's stores come the same way. ([PreviewModifier](https://developer.apple.com/documentation/swiftui/previewmodifier))

## Stacks and layout
- **`.leading` and `.trailing`,** never left and right, so layouts mirror for right-to-left languages. `Spacer()` pushes groups apart. ([Using stacks to arrange views](https://developer.apple.com/tutorials/app-dev-training/using-stacks-to-arrange-views))
- **A bare `.padding()`** takes the platform's default; name edges only for the exception.
- **Spacing:** kit components space their parts with ForgeTokens (`Tokens.Spacing`), as design values; pages and their margins take the system default. The lint covers literal colors and font sizes; spacing is a review's job, and the Gallery's stage sizes are exempt.
- **Modifiers on a container apply to its children** (`HStack { … }.font(.caption)`), and their order matters.
- **Grids adapt:** `LazyVGrid` with `GridItem(.adaptive(minimum:))` reflows by width. It reflows at the largest text sizes only when the minimum scales too: a `@ScaledMetric`, or doubled at the accessibility sizes (rule 44). ([LazyVGrid](https://developer.apple.com/documentation/swiftui/lazyvgrid), [ScaledMetric](https://developer.apple.com/documentation/swiftui/scaledmetric))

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
- **A row that opens something is `NavigationLink(value:)`,** which draws the system's chevron (rule 10). ([HIG: Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables))
- **Choosing one of a list is a `Picker`** with `.pickerStyle(.inline)` in the `List`: it draws the check and the selected trait. ([Picker](https://developer.apple.com/documentation/swiftui/picker))
- **Editing and selection take a writable `EditMode` binding,** never `.constant`, so the system can change it. ([List](https://developer.apple.com/documentation/swiftui/list), [EditMode](https://developer.apple.com/documentation/swiftui/editmode))
- **Context menus give a preview** of the item they act on. ([contextMenu(menuItems:preview:)](https://developer.apple.com/documentation/swiftui/view/contextmenu(menuitems:preview:)), [HIG: Context menus](https://developer.apple.com/design/human-interface-guidelines/context-menus))
- **An empty list shows `ContentUnavailableView`** (rule 22). ([ContentUnavailableView](https://developer.apple.com/documentation/swiftui/contentunavailableview))
- **A few rows in a card are a `RowsCard`;** in a Siri snippet, a widget or a Live Activity they're `CardRows`, its rows without the card, since the system draws the platter (rule 51).
- **Never stacks with dividers drawn by hand.** A `List` brings separators, selection, swipe actions, accessibility and the grouped background for free (rule 51; the ban itself is our own rule).

## Cards
SwiftUI has no card container; a card is a look on one of two native containers (rule 50, decision C1). Not building a container of our own is our rule.
- **A card that only shows something is a `GroupBox`** with the kit's style: `.groupBoxStyle(.card)`. ([GroupBoxStyle](https://developer.apple.com/documentation/swiftui/groupboxstyle))
- **A card that opens something is a `NavigationLink` or `Button`** with the kit's button style: `.buttonStyle(.card)`. It's the same idea as Apple's only card API, tvOS's [`CardButtonStyle`](https://developer.apple.com/documentation/swiftui/cardbuttonstyle): a tappable card is a button style. (Apple's is tvOS-only and a `PrimitiveButtonStyle`.)
- **A control inside a card that opens something sits beside the card's button, not in its label:** an overlay from outside, or an accessibility action. A button's label is its content, so a control inside it can't be reached on its own. ([Button](https://developer.apple.com/documentation/swiftui/button))
- **The edge and size come from the environment** (the kit's card options), set once on a container, not passed to each card: our own rule, modeled on `controlSize`. ([Environment values](https://developer.apple.com/documentation/swiftui/environmentvalues))
- **A card in a `List` row is plain content:** a `VStack` of a headline and `Label`s, with the row's color from `.listRowBackground`. ([Creating a card view](https://developer.apple.com/tutorials/app-dev-training/creating-a-card-view))
- **Variants are styles,** named for the look with a static short form: `extension GroupBoxStyle where Self == CardGroupBoxStyle { static var card: … }`, as Apple names `.bordered` and `.iconOnly`. ([LabelStyle](https://developer.apple.com/documentation/swiftui/labelstyle), [ButtonStyle](https://developer.apple.com/documentation/swiftui/buttonstyle))
- **Size and fill follow the environment** where Apple has a value for it: `controlSize` and `backgroundStyle`. ([controlSize](https://developer.apple.com/documentation/swiftui/view/controlsize(_:)), [backgroundStyle](https://developer.apple.com/documentation/swiftui/view/backgroundstyle(_:)))
- **Shapes inside a card are concentric** with it (`ConcentricRectangle`); the card style sets the container shape, so callers don't. ([ConcentricRectangle](https://developer.apple.com/documentation/swiftui/concentricrectangle), [containerShape(_:)](https://developer.apple.com/documentation/swiftui/view/containershape(_:)-3br47))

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
- **The circle is the HIG's button appearance for search as a tab:** it focuses the field at once (rule 11). ([HIG: Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields))
- **Scopes, tokens and suggestions are the system's:** `searchScopes`, `searchable(text:tokens:)`, `searchSuggestions`; no results is `ContentUnavailableView.search`. ([ContentUnavailableView](https://developer.apple.com/documentation/swiftui/contentunavailableview))

## Sheets and presentation
- **A sheet is its own view:** it owns its stack, its title and its close and confirm buttons, and dismisses with `@Environment(\.dismiss)`. The presenter owns whether it's shown and the data it's given. Tasks use the kit's `TaskSheet` (rule 16). ([Updating app data](https://developer.apple.com/tutorials/app-dev-training/updating-app-data), [ButtonRole.close](https://developer.apple.com/documentation/swiftui/buttonrole/close))
- **A sheet's X is `Button(role: .close)` in a `ToolbarItem` with its placement written out,** by the title style (rule 16): a large title puts it trailing (`.topBarTrailing`); an inline title or a task sheet puts it leading (`.cancellationAction`); a page pushed inside a sheet has back leading and X trailing. ([HIG: Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets))
- **An optional model drives its sheet or alert:** `.sheet(item:)` and `.alert(_:item:)`, never a hand-made `Binding(get:set:)`. Confirmation dialogs, which have no `item:` form, take a `@State` Bool with `presenting:` the model they act on. ([sheet(item:onDismiss:content:)](https://developer.apple.com/documentation/swiftui/view/sheet(item:ondismiss:content:)), [alert(_:item:actions:message:)](https://developer.apple.com/documentation/swiftui/view/alert(_:item:actions:message:)), [confirmationDialog(_:isPresented:titleVisibility:presenting:actions:message:)](https://developer.apple.com/documentation/swiftui/view/confirmationdialog(_:ispresented:titlevisibility:presenting:actions:message:)))
- **Errors that need an answer use `.alert(error:)`** with a `LocalizedError`. ([alert(error:actions:message:)](https://developer.apple.com/documentation/swiftui/view/alert(error:actions:message:)))
- **Swiping a sheet away is allowed,** and asks with `dismissalConfirmationDialog` while there are changes. `.interactiveDismissDisabled()` only while saving, or for a first launch that must end with its button. ([dismissalConfirmationDialog](https://developer.apple.com/documentation/swiftui/view/dismissalconfirmationdialog(_:shouldpresent:actions:)), [HIG: Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets))
- **A resizable sheet shows its grabber.** ([HIG: Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets))
- **A confirmation dialog is anchored to the button that started it,** destructive action first; it adds Cancel itself (rule 21). ([HIG: Action sheets](https://developer.apple.com/design/human-interface-guidelines/action-sheets))
- **Popovers become sheets in compact views:** let `.popover` adapt; never keep a popover on iPhone. Over a sheet, push inside it (rule 15) or use a `Menu`. ([HIG: Popovers](https://developer.apple.com/design/human-interface-guidelines/popovers))
- **An inspector is `.inspector`,** which becomes a sheet in a compact size class; a sheet's size on iPad is `presentationSizing`. ([inspector(isPresented:content:)](https://developer.apple.com/documentation/swiftui/view/inspector(ispresented:content:)), [presentationSizing(_:)](https://developer.apple.com/documentation/swiftui/view/presentationsizing(_:)))
- **The camera and editors are a `fullScreenCover`** with their own stack, zooming from their source (`navigationTransition(.zoom)`), closing with an X; the tab bar hides only under such a modal (rule 7). ([fullScreenCover(isPresented:onDismiss:content:)](https://developer.apple.com/documentation/swiftui/view/fullscreencover(ispresented:ondismiss:content:)), [HIG: Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars))
- **Tips are TipKit:** `popoverTip` on the control it teaches, `TipGroup(.ordered)` for one at a time, `.tipViewStyle` for the look (rule 27). ([TipKit](https://developer.apple.com/documentation/tipkit), [popoverTip(_:arrowEdge:action:)](https://developer.apple.com/documentation/swiftui/view/popovertip(_:arrowedge:action:)), [HIG: Offering help](https://developer.apple.com/design/human-interface-guidelines/offering-help))
- See [Modal presentations](https://developer.apple.com/documentation/swiftui/modal-presentations) for the rest.

## Editing
- **An editor is a `Form`** with `Section`s; it adapts its controls to the platform. ([Form](https://developer.apple.com/documentation/swiftui/form))
- **Edit a copy and commit on Done,** so Cancel leaves the original untouched. ([Passing data with bindings](https://developer.apple.com/tutorials/app-dev-training/passing-data-with-bindings))
- **System inputs before anything custom:** `TextField(value:format:)`, `Stepper`, `Slider`, `Picker`, `Toggle`, and `LabeledContent` for a title beside a control. A model property bridges types for a control (`lengthAsDouble` for a `Slider`). ([TextField](https://developer.apple.com/documentation/swiftui/textfield), [LabeledContent](https://developer.apple.com/documentation/swiftui/labeledcontent))
- **A picker of a model's options** is its own view with a `@Binding`, `.pickerStyle(.navigationLink)` where the list is long.

## Data flow
- **One source of truth per value:** `@State private` where it's owned, `@Binding` for a child that writes, a plain `let` for one that only reads. ([Managing data flow between views](https://developer.apple.com/tutorials/app-dev-training/managing-data-flow-between-views))
- **Reference models are `@Observable` classes,** owned by `@State` in their owner, handed down with `.environment(_:)` and read with `@Environment(Model.self)`; children write through `@Bindable`. Never `ObservableObject`, `@StateObject` or `@Published`: Apple doesn't deprecate them, so this is our rule, and the spelling lint catches it. ([Making classes observable](https://developer.apple.com/tutorials/app-dev-training/making-classes-observable), [Managing model data in your app](https://developer.apple.com/documentation/swiftui/managing-model-data-in-your-app))
- **Views never reach for `.shared`:** our own rule (decision C4). The app's shared stores are passed in once at the root (`.environment(AppRouter.shared)`); App Intents, notifications and background work keep using `.shared`, and immutable caches (`PrintedMarkArtwork.shared`) are fine.
- **Options are environment values,** declared with `@Entry` and read by the styles that need them, not parameters threaded through every view. Per-child options inside a container of ours are container values. ([EnvironmentValues](https://developer.apple.com/documentation/swiftui/environmentvalues), [Entry()](https://developer.apple.com/documentation/swiftui/entry()), [ContainerValues](https://developer.apple.com/documentation/swiftui/containervalues))
- **Per-window state, such as the selected tab and a stack's path, is `@SceneStorage`;** the app adopts it in Phase 1. ([SceneStorage](https://developer.apple.com/documentation/swiftui/scenestorage))

## Theming
- **The tint is the `AccentColor` asset,** read as `.tint` (or the kit's `tintColor` where an API needs a `Color`); never a color named in code (rule 30). ([tint(_:)](https://developer.apple.com/documentation/swiftui/view/tint(_:)), [TintShapeStyle](https://developer.apple.com/documentation/swiftui/tintshapestyle))
- **A person's look is values, never branches:** `.appAppearance(_:)` once at the root, `@Environment(\.tintColor)` for the accent as a `Color`, and the change made inside `withAnimation` (rule 53). `\.tintColor` is always a concrete color, safe to pass to `.tint(_:)`; `Color.accentColor` and `.tint` follow the tint in use, so passing either to `.tint(_:)` makes it refer to itself. Below the root, never `.tint(nil)` (a conditional such as `.tint(isOn ? .red : nil)` included): apply the modifier only to the view whose tint changes. An explicit tint, `tintColor` included, fills a bordered button with it, unlike the inherited one. ([tint(_:)](https://developer.apple.com/documentation/swiftui/view/tint(_:)), [preferredColorScheme(_:)](https://developer.apple.com/documentation/swiftui/view/preferredcolorscheme(_:)))
- **System colors stay dynamic:** `.secondary`, the fills and the grouped backgrounds, never token copies of their values, which don't lift in sheets and popovers. ([HIG: Color](https://developer.apple.com/design/human-interface-guidelines/color), [HIG: Dark Mode](https://developer.apple.com/design/human-interface-guidelines/dark-mode))
- **Product colors are ForgeTokens' named colors** (printer states, heat, filament), never stand-ins for the tint (rule 32).
- **Text over art uses hierarchical styles:** set the foreground once and use `.secondary` under it, never a hand-picked white opacity. ([HierarchicalShapeStyle.secondary](https://developer.apple.com/documentation/swiftui/hierarchicalshapestyle/secondary))
- **A per-item color has the shape of Scrumdinger's `Theme`:** a `String`, `CaseIterable`, `Identifiable`, `Codable` enum naming color sets, each with a color for text on it. Ours is `IdentityColor`. Its contrast color is never named `accentColor`, which reads like SwiftUI's tint.

## Glass and materials
- **Glass is the control layer** (rule 33): bars, sheets and menus get it from iOS; a custom floating control uses `glassEffect`, applied after its appearance modifiers. ([Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views), [glassEffect(_:in:)](https://developer.apple.com/documentation/swiftui/view/glasseffect(_:in:)))
- **Several glass shapes share one `GlassEffectContainer`,** side by side, so they blend and morph. Never glass on glass: things on glass use fills and vibrancy. ([GlassEffectContainer](https://developer.apple.com/documentation/swiftui/glasseffectcontainer), [Meet Liquid Glass](https://developer.apple.com/videos/play/wwdc2025/219/))
- **Variants are Apple's `Glass` values** (`.regular`, `.clear`, `.tint(_:)`, `.interactive()`), passed through, never an enum of ours; "on" is the glass's own tint, not a fill painted inside it. ([Glass](https://developer.apple.com/documentation/swiftui/glass))
- **No fallbacks of ours:** glass adapts by itself to Reduce Transparency and Increase Contrast. ([HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials))
- **Clear glass only over rich media,** with a dimming layer when it's bright. Content over a picture uses a standard material with hierarchical text styles. ([HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials))

## Symbols
- **SF Symbols by name;** symbol effects (`symbolEffect`) follow the kit's motion policy like any other motion. ([symbolEffect(_:options:value:)](https://developer.apple.com/documentation/swiftui/view/symboleffect(_:options:value:)), [HIG: SF Symbols](https://developer.apple.com/design/human-interface-guidelines/sf-symbols))
- **A custom symbol has a label,** so VoiceOver doesn't read its asset name: `Image(_:bundle:label:)`. ([Image(_:variableValue:bundle:label:)](https://developer.apple.com/documentation/swiftui/image/init(_:variablevalue:bundle:label:)))
- **Our custom symbols use template v5.0 with no Draw annotations,** so `.drawOn` and the draw variable mode work only on Apple's symbols (rule 37).

## Motion and haptics
- **Through the kit's policy, in kit pieces and patterns:** `.paced(_:value:moves:)` for implicit animation and `withAnimation(motion.resolve(…))` for explicit, not a raw `.animation(_:value:)` or a read of `accessibilityReduceMotion`. Entries and scenes may animate directly; that, and an exact curve or duration, is a note, while Reduce Motion, a lost animation or a glitch is a fix (rule 40). `forgeMotion` combines the app's motion speed with the device's Reduce Motion by itself, so a preview or widget without the root modifier still honors it. ([accessibilityReduceMotion](https://developer.apple.com/documentation/swiftui/environmentvalues/accessibilityreducemotion))
- **Springs from the tokens:** `Animation.forge()` is a spring (`.smooth(duration:)`), which keeps its velocity when interrupted; `.forge(duration:easing:)` keeps the token's curve for motion nothing interrupts. ([smooth(duration:extraBounce:)](https://developer.apple.com/documentation/swiftui/animation/smooth(duration:extrabounce:)), [Animate with springs](https://developer.apple.com/videos/play/wwdc2023/10158/))
- **Say when it moves:** a change that moves, scales or turns something (a sliding selection, a zoom, a pan, a fan-out) passes `moves: true` to `.paced`, or animates with `withAnimation(motion.resolveMovement(…))`; fades and color changes use `.paced(_:value:)` and `motion.resolve(…)`; insertions go through `motion.transition(_:)`. A loop is a `phaseAnimator` or `TimelineView` with its animation from `resolveMovement`, never a `Task.sleep` loop. ([phaseAnimator(_:content:animation:)](https://developer.apple.com/documentation/swiftui/view/phaseanimator(_:content:animation:)))
- **Reduce Motion lands movement at once, fades the rest,** and stops decorative loops (rule 39): `motion.resolveMovement` returns nil when motion is reduced, so the change lands at once; `motion.resolve` returns a quick ease-in-out (the `quick` token), and nil only at speed 0; `motion.transition(_:)` turns move and scale transitions into `.opacity`. Information keeps updating; only its animation changes. ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility), [HIG: Motion](https://developer.apple.com/design/human-interface-guidelines/motion))
- **Things grow from their source** with the zoom transition, through ForgeUI's `zoomSource` and `zoomTransition`. ([navigationTransition(_:)](https://developer.apple.com/documentation/swiftui/view/navigationtransition(_:)), [matchedTransitionSource(id:in:)](https://developer.apple.com/documentation/swiftui/view/matchedtransitionsource(id:in:)))
- **Loops and steps are `phaseAnimator` or `keyframeAnimator`; clocks are `TimelineView`,** never a `repeatForever` toggle or a loop of `Task.sleep`. ([phaseAnimator(_:trigger:content:animation:)](https://developer.apple.com/documentation/swiftui/view/phaseanimator(_:trigger:content:animation:)), [keyframeAnimator](https://developer.apple.com/documentation/swiftui/view/keyframeanimator(initialvalue:repeating:content:keyframes:)), [TimelineView](https://developer.apple.com/documentation/swiftui/timelineview))
- **Scroll-linked effects are subtle** (`scrollTransition`, `visualEffect`), explain where something is, and stop with Reduce Motion (rule 38). ([scrollTransition(_:axis:transition:)](https://developer.apple.com/documentation/swiftui/view/scrolltransition(_:axis:transition:)), [visualEffect(_:)](https://developer.apple.com/documentation/swiftui/view/visualeffect(_:)))
- **Haptics follow people's actions:** `sensoryFeedback`, with `condition:` when a Bool trigger should play only one way, and never for something that changes while scrolling. ([sensoryFeedback(_:trigger:condition:)](https://developer.apple.com/documentation/swiftui/view/sensoryfeedback(_:trigger:condition:)), [HIG: Playing haptics](https://developer.apple.com/design/human-interface-guidelines/playing-haptics))

## Accessibility
Apple teaches these from the first lesson. ([Accessibility](https://developer.apple.com/documentation/swiftui/view-accessibility))
- **Combine label-and-value rows:** `.accessibilityElement(children: .combine)`; a summarized group uses `.ignore` with its own label and value.
- **Card and section titles are headers:** `.accessibilityAddTraits(.isHeader)`.
- **Every icon-only button has a label,** usually from `Label` with `.labelStyle(.iconOnly)` rather than an image alone.
- **Units are spoken in words** ("10 minute print"), not read as symbols.
- **A slider speaks its value;** a visible duplicate of it is hidden from VoiceOver.
- **Text scales and layouts reflow;** contrast follows rule 41 in Light and Dark (rules 41, 44).
- **Items that must stay small,** such as the tab bar's accessory, show the large content viewer. ([accessibilityShowsLargeContentViewer()](https://developer.apple.com/documentation/swiftui/view/accessibilityshowslargecontentviewer()))

**Custom controls**
- **Every gesture has an accessibility action:** `accessibilityAction(named:)`, `accessibilityAdjustableAction` for a dial or scrubber, `accessibilityZoomAction`, and Magic Tap for the main action.
- **A control drawn by hand reads as its native twin** with `accessibilityRepresentation`; a toggle drawn from a button adds `toggleTraits(isOn:)`, and a selection style adds `.isSelected`.
- **Focus moves with `AccessibilityFocusState`** when a tour or overlay changes what matters.
- **Reading order follows the layout,** so columns built side by side are a `Layout` that places items in order. `accessibilitySortPriority` orders siblings in one container only; it can't interleave two lazy stacks.
- ([accessibilityAdjustableAction(_:)](https://developer.apple.com/documentation/swiftui/view/accessibilityadjustableaction(_:)), [accessibilityRepresentation(representation:)](https://developer.apple.com/documentation/swiftui/view/accessibilityrepresentation(representation:)))

## Extending SwiftUI
How the kit changes a control without replacing it (rule 49).
- **Style protocols with short forms:** `ButtonStyle` for a look, `PrimitiveButtonStyle` for a look and its interaction (a hold, a long press), which runs the action with `configuration.trigger()`. ([Button](https://developer.apple.com/documentation/swiftui/button), [PrimitiveButtonStyle](https://developer.apple.com/documentation/swiftui/primitivebuttonstyle))
- **Build on the current style** with `Toggle(configuration)`, `ProgressView(configuration)` and their kin. ([ToggleStyle](https://developer.apple.com/documentation/swiftui/togglestyle))
- **Read the environment and keep the configuration:** a style takes `.tint`, `controlSize` and `isEnabled` from the environment, never a parameter for them, and keeps `configuration.label` in the accessibility tree. ([TintShapeStyle](https://developer.apple.com/documentation/swiftui/tintshapestyle))
- **Some style protocols are closed:** `PickerStyle`, `TextFieldStyle`, `ListStyle` and `TabViewStyle` have no public `makeBody`. A control with a Picker's shape is then a container of ours.
- **Containers take content:** `@ViewBuilder` content read with `ForEach(subviews:)` or `Group(subviews:)`, per-item options as `ContainerValues`, selection from the caller's `.tag`. `RowsCard` and `HorizontalMenu` are the examples; the kit's other Picker-shaped pieces (`ChoiceList`, `FloatingModeSwitch`, `CaptureModeStrip`, `GlassToolPalette`, `SortPicker`) take content the same way. ([Creating custom container views](https://developer.apple.com/documentation/swiftui/creating-custom-container-views), [Group(subviews:transform:)](https://developer.apple.com/documentation/swiftui/group/init(subviews:transform:)), [ForEach(subviews:content:)](https://developer.apple.com/documentation/swiftui/foreach/init(subviews:content:)))
- **Modifiers don't branch:** an `if` or `switch` inside a modifier makes two copies of the content, so state resets. Fold the condition into the arguments (`.redacted(reason: loading ? .placeholder : [])`); a branch inside an overlay is fine. ([Demystify SwiftUI](https://developer.apple.com/videos/play/wwdc2021/10022/))
- **`AnyView` only at a real type-erasure boundary,** such as the Gallery's registry; rows are `@ViewBuilder` content. ([Demystify SwiftUI containers](https://developer.apple.com/videos/play/wwdc2024/10146/))
- **Types nested in a generic view are hoisted** to the top level with a typealias, as Apple hoists `NavigationSplitViewVisibility`, so callers never write `View<AnyView>.Style`.

## Spellings
Apple's docs mark these deprecated. Most are soft deprecations the compiler doesn't flag, so "deprecations fail the build" catches only the hard ones; the spelling lint (`SourceLintTests`) is what catches the rest. Never write the left column. Swift Charts' own `cornerRadius(_:style:)` on a mark is current and stays.

| Never | Write |
|---|---|
| `foregroundColor(_:)` | [`foregroundStyle(_:)`](https://developer.apple.com/documentation/swiftui/view/foregroundstyle(_:)) |
| `cornerRadius(_:)` | [`clipShape(_:style:)`](https://developer.apple.com/documentation/swiftui/view/clipshape(_:style:)), or `.background(_, in: .rect(cornerRadius:))` |
| `Section(header:)` | [`Section("…")`](https://developer.apple.com/documentation/swiftui/section) or `Section { … } header: { … }` |
| `.navigationBarLeading`, `.navigationBarTrailing` | [`.topBarLeading`, `.topBarTrailing`](https://developer.apple.com/documentation/swiftui/toolbaritemplacement/topbartrailing) |
| `.toolbar(.hidden, for:)` | [`toolbarVisibility(_:for:)`](https://developer.apple.com/documentation/swiftui/view/toolbarvisibility(_:for:)) |
| `.mask(_:)` | [`mask(alignment:_:)`](https://developer.apple.com/documentation/swiftui/view/mask(alignment:_:)) |
| `.system(_:design:)` | [`system(_:design:weight:)`](https://developer.apple.com/documentation/swiftui/font/system(_:design:weight:)) |
| `PreviewProvider` | `#Preview` |

Our own rules, which Apple doesn't deprecate: `ObservableObject` (the lint catches it) and `NavigationLink(destination:)` (a review catches it), both above.

## Apple's references
**Tutorials and samples**
- [Develop in Swift](https://developer.apple.com/tutorials/develop-in-swift): maintained, today's SwiftUI. Read first. It names Liquid Glass but doesn't teach its API; the glass sources are below.
- [App Dev Training](https://developer.apple.com/tutorials/app-dev-training): Scrumdinger (SwiftUI) and Today (UIKit lists). The patterns, not every spelling. Its chapters are linked above; [Adopting collection views](https://developer.apple.com/tutorials/app-dev-training/adopting-collection-views) covers UIKit lists.
- [Landmarks: Building an app with Liquid Glass](https://developer.apple.com/documentation/swiftui/landmarks-building-an-app-with-liquid-glass): Apple's current sample. The old [Introducing SwiftUI](https://developer.apple.com/tutorials/swiftui) tutorial, also Landmarks, is history only.
- Reading them with tools: the pages render in the browser, so fetch their DocC JSON at `https://developer.apple.com/tutorials/data/tutorials/app-dev-training/<chapter>.json`.

**Liquid Glass**
- [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass), [Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views), WWDC25 [Meet Liquid Glass](https://developer.apple.com/videos/play/wwdc2025/219/)

**Style protocols, containers and environment values**
- [`LabelStyle`](https://developer.apple.com/documentation/swiftui/labelstyle), [`GroupBoxStyle`](https://developer.apple.com/documentation/swiftui/groupboxstyle), [`ButtonStyle`](https://developer.apple.com/documentation/swiftui/buttonstyle), [`PrimitiveButtonStyle`](https://developer.apple.com/documentation/swiftui/primitivebuttonstyle), [`ToggleStyle`](https://developer.apple.com/documentation/swiftui/togglestyle)
- [Creating custom container views](https://developer.apple.com/documentation/swiftui/creating-custom-container-views), [`ContainerValues`](https://developer.apple.com/documentation/swiftui/containervalues)
- [`controlSize(_:)`](https://developer.apple.com/documentation/swiftui/view/controlsize(_:)), [`backgroundStyle(_:)`](https://developer.apple.com/documentation/swiftui/view/backgroundstyle(_:))

**The tab bar** (`app-structure.md`; ForgeUI wraps each in `Kit/Adaptations.swift`)
- [`TabRole.search`](https://developer.apple.com/documentation/swiftui/tabrole/search), [`tabViewSearchActivation(_:)`](https://developer.apple.com/documentation/swiftui/view/tabviewsearchactivation(_:)), [`tabBarMinimizeBehavior(_:)`](https://developer.apple.com/documentation/swiftui/view/tabbarminimizebehavior(_:)), [`tabViewBottomAccessory(isEnabled:content:)`](https://developer.apple.com/documentation/swiftui/view/tabviewbottomaccessory(isenabled:content:))

**Human Interface Guidelines** (the pages behind `ui-rules.md`; each rule links its own)
- [Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars), [Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets), [Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars), [Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables), [Materials](https://developer.apple.com/design/human-interface-guidelines/materials), [Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields), [Layout](https://developer.apple.com/design/human-interface-guidelines/layout), [Motion](https://developer.apple.com/design/human-interface-guidelines/motion), [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)

**Not to copy from the tutorials**
- Sample data read by the shipped app's root, or behind `#if DEBUG`.
- Cells that look rows up by index, and titles used as identifiers.
- Mutable `static var` sample data, which Swift 6's concurrency checking rejects.
- A sheet built inline in its presenter (Creating the edit view does this; Updating app data moves it into its own view).
- The deprecated spellings above, which some chapters still use.
