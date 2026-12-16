# How we write SwiftUI

**Status:** Current (Phase 0c, [forge-ios#245](https://github.com/h3ckman/forge-ios/issues/245)) · **Updated:** 2026-12-15 · **Part of:** forge `docs/plans/polish/phase-0/conventions.md`; the research behind it is forge `docs/research/apple-tutorials.md`

The conventions Apple teaches, written in today's APIs, as short rules with the Apple page behind each one. ForgeUI and the Gallery follow them once Phase 0c is done; the app's own screens catch up in Phase 1 (decision C8).

## How to use this page
- Read it before UI work, with [`ui-rules.md`](ui-rules.md): the rules say what people see; this page says how the SwiftUI is written.
- When a rule here and a tutorial disagree on a spelling, this page and Apple's API documentation win: the tutorials lag the SDK.
- Apple's references are listed at the end. Develop in Swift is the current one; App Dev Training is for its patterns; the Landmarks tutorials are history only.

## Files and previews
- **One type per file,** named after it; views end in `View`. Extensions go in `Type+Purpose.swift` (`Project+Sample.swift`). ([Navigating the sample project](https://developer.apple.com/tutorials/app-dev-training/navigating-the-sample-project))
- **Sample data is a static on the model** (`static let sampleData`), immutable (`let`, never `static var`), and kept out of what the shipped app reads.
- **Every app view has a `#Preview`.** A binding comes from `@Previewable @State`; a pushed view's preview wraps it in a `NavigationStack`. A kit view's preview is its Gallery entry, which shows every variant at every layout class, so `#Preview` is optional in ForgeUI. ([Previews in Xcode](https://developer.apple.com/documentation/swiftui/previews-in-xcode))
- **Sample stores come from a `PreviewModifier`** exposed as a trait, `#Preview(traits: .sampleLibrary)`, never from the real iCloud folder. ([PreviewModifier](https://developer.apple.com/documentation/swiftui/previewmodifier))

## Stacks and layout
- **`.leading` and `.trailing`,** never left and right, so layouts mirror for right-to-left languages. `Spacer()` pushes groups apart. ([Using stacks to arrange views](https://developer.apple.com/tutorials/app-dev-training/using-stacks-to-arrange-views))
- **A bare `.padding()`** takes the platform's default; name edges only for the exception.
- **Spacing from ForgeTokens** (`Tokens.Spacing`) only where the default won't do. The lint covers literal colors and font sizes; spacing is a review's job, and the Gallery's stage sizes are exempt.
- **Modifiers on a container apply to its children** (`HStack { … }.font(.caption)`), and their order matters.
- **Grids adapt:** `LazyVGrid` with `GridItem(.adaptive(minimum:))`, so columns reflow by width and at the largest text sizes (rule 44). ([LazyVGrid](https://developer.apple.com/documentation/swiftui/lazyvgrid))

## Lists
- **A list is a `List`** (or a `Form` for settings and editors), over `Identifiable` data, in `Section("…")`s. ([Displaying data in a list](https://developer.apple.com/tutorials/app-dev-training/displaying-data-in-a-list))
- **Rows are `Label`s and `LabeledContent`,** with `.swipeActions` or `.onDelete` for row actions and `.listRowBackground(_:)` for a row's color. ([LabeledContent](https://developer.apple.com/documentation/swiftui/labeledcontent), [swipeActions](https://developer.apple.com/documentation/swiftui/view/swipeactions(edge:allowsfullswipe:content:)))
- **An empty list shows `ContentUnavailableView`** (rule 22). ([ContentUnavailableView](https://developer.apple.com/documentation/swiftui/contentunavailableview))
- **Never stacks with dividers drawn by hand.** A `List` brings separators, selection, swipe actions, accessibility and the grouped background for free (rule 51).

## Cards
SwiftUI has no card container; a card is a look on one of two native containers (rule 50, decision C1).
- **A card that only shows something is a `GroupBox`** with the kit's style: `.groupBoxStyle(.card)`. ([GroupBoxStyle](https://developer.apple.com/documentation/swiftui/groupboxstyle))
- **A card that opens something is a `NavigationLink` or `Button`** with the kit's button style: `.buttonStyle(.card)`. Apple's only card API is the same shape: tvOS's [`CardButtonStyle`](https://developer.apple.com/documentation/swiftui/cardbuttonstyle).
- **The edge and size come from the environment** (the kit's card options), set once on a container, not passed to each card. ([Environment values](https://developer.apple.com/documentation/swiftui/environmentvalues))
- **A card in a `List` row is plain content:** a `VStack` of a headline and `Label`s, with the row's color from `.listRowBackground`. ([Creating a card view](https://developer.apple.com/tutorials/app-dev-training/creating-a-card-view))
- **Variants are styles,** named for the look with a static short form: `extension GroupBoxStyle where Self == CardGroupBoxStyle { static var card: … }`, as Apple names `.bordered` and `.iconOnly`. ([LabelStyle](https://developer.apple.com/documentation/swiftui/labelstyle), [ButtonStyle](https://developer.apple.com/documentation/swiftui/buttonstyle))
- **Size and fill follow the environment** where Apple has a value for it: `controlSize` and `backgroundStyle`. ([controlSize](https://developer.apple.com/documentation/swiftui/view/controlsize(_:)), [backgroundStyle](https://developer.apple.com/documentation/swiftui/view/backgroundstyle(_:)))

## Navigation and sheets
- **`NavigationStack` at a tab's root,** `NavigationSplitView` for two columns with a placeholder detail; the pushed view sets its own title. ([Creating a navigation hierarchy](https://developer.apple.com/tutorials/app-dev-training/creating-a-navigation-hierarchy))
- **Links are data-driven:** `NavigationLink(value:)` with a small `Hashable` route per stack and `navigationDestination(for:)` at the stack's root; never `NavigationLink(destination:)` or `NavigationLink { … } label:`. Apple doesn't deprecate those, so the build can't catch them: this is our rule, and a review catches it. ([navigationDestination(for:destination:)](https://developer.apple.com/documentation/swiftui/view/navigationdestination(for:destination:)))
- **Toolbars use semantic placements:** `.cancellationAction`, `.confirmationAction`, `.primaryAction`, then `.topBarLeading` and `.topBarTrailing`. ([Working with toolbars](https://developer.apple.com/tutorials/app-dev-training/working-with-toolbars), [ToolbarItemPlacement](https://developer.apple.com/documentation/swiftui/toolbaritemplacement))
- **The presenter owns a sheet's stack,** its title and its close and confirm; the sheet dismisses with `@Environment(\.dismiss)`. Tasks use the kit's `TaskSheet` (rule 16). ([Creating the edit view](https://developer.apple.com/tutorials/app-dev-training/creating-the-edit-view))
- **An optional model drives its sheet or alert:** `.sheet(item:)`, never a hand-made `Binding(get:set:)`. Errors are an `Identifiable` wrapper shown the same way. ([sheet(item:onDismiss:content:)](https://developer.apple.com/documentation/swiftui/view/sheet(item:ondismiss:content:)), [Handling errors](https://developer.apple.com/tutorials/app-dev-training/handling-errors))
- **Sheets and alerts take `item:`; confirmation dialogs,** which have no `item:` form, take a `@State` Bool with `presenting:` the model they act on. ([alert(_:item:actions:message:)](https://developer.apple.com/documentation/swiftui/view/alert(_:item:actions:message:)), [confirmationDialog(_:isPresented:titleVisibility:presenting:actions:message:)](https://developer.apple.com/documentation/swiftui/view/confirmationdialog(_:ispresented:titlevisibility:presenting:actions:message:)))
- **`.interactiveDismissDisabled()`** while a sheet creates something; the kit's `TaskSheet` asks before discarding (rule 21).

## Editing
- **An editor is a `Form`** with `Section`s; it adapts its controls to the platform. ([Form](https://developer.apple.com/documentation/swiftui/form))
- **Edit a copy and commit on Done,** so Cancel leaves the original untouched. ([Passing data with bindings](https://developer.apple.com/tutorials/app-dev-training/passing-data-with-bindings))
- **System inputs before anything custom:** `TextField(value:format:)`, `Stepper`, `Slider`, `Picker`, `Toggle`. A model property bridges types for a control (`lengthAsDouble` for a `Slider`). ([TextField](https://developer.apple.com/documentation/swiftui/textfield))
- **A picker of a model's options** is its own view with a `@Binding`, `.pickerStyle(.navigationLink)` where the list is long.

## Data flow
- **One source of truth per value:** `@State private` where it's owned, `@Binding` for a child that writes, a plain `let` for one that only reads. ([Managing data flow between views](https://developer.apple.com/tutorials/app-dev-training/managing-data-flow-between-views))
- **Reference models are `@Observable` classes,** owned by `@State` in their owner, handed down with `.environment(_:)` and read with `@Environment(Model.self)`; children write through `@Bindable`. Never `ObservableObject`, `@StateObject` or `@Published`: Apple doesn't deprecate them, so this is our rule, and a review catches it. ([Making classes observable](https://developer.apple.com/tutorials/app-dev-training/making-classes-observable), [Managing model data in your app](https://developer.apple.com/documentation/swiftui/managing-model-data-in-your-app))
- **Views never reach for `.shared`.** The app's shared stores are passed in once at the root (`.environment(AppRouter.shared)`); App Intents, notifications and background work keep using `.shared` (decision C4).
- **Options are environment values,** read by the styles that need them, not parameters threaded through every view. ([Entry()](https://developer.apple.com/documentation/swiftui/entry()))

## Theming
- **The tint is the `AccentColor` asset,** read as `.tint`; never a color named in code (rule 30). ([tint(_:)](https://developer.apple.com/documentation/swiftui/view/tint(_:)))
- **Product colors are ForgeTokens' named colors** (printer states, heat, filament), never stand-ins for the tint (rule 32).
- **A per-item color has the shape of Scrumdinger's `Theme`:** a `String`, `CaseIterable`, `Identifiable`, `Codable` enum naming color sets, each with a color for text on it. Ours is `IdentityColor`. Its contrast color is never named `accentColor`, which reads like SwiftUI's tint.

## Accessibility
Apple teaches these from the first lesson. ([Accessibility](https://developer.apple.com/documentation/swiftui/view-accessibility))
- **Combine label-and-value rows:** `.accessibilityElement(children: .combine)`; a summarized group uses `.ignore` with its own label and value.
- **Card and section titles are headers:** `.accessibilityAddTraits(.isHeader)`.
- **Every icon-only button has a label,** usually from `Label` with `.labelStyle(.iconOnly)` rather than an image alone.
- **Units are spoken in words** ("10 minute print"), not read as symbols.
- **A slider speaks its value;** a visible duplicate of it is hidden from VoiceOver.
- **Text scales and layouts reflow;** contrast is at least 4.5:1 in Light and Dark (rules 41, 44).

## Spellings
Apple's docs mark these deprecated; most are soft deprecations the compiler doesn't flag, so the spelling lint (`SourceLintTests`) catches them, not the build. Never write the left column. Swift Charts' own `cornerRadius(_:style:)` on a mark is current and stays.

| Never | Write |
|---|---|
| `foregroundColor(_:)` | [`foregroundStyle(_:)`](https://developer.apple.com/documentation/swiftui/view/foregroundstyle(_:)) |
| `cornerRadius(_:)` | [`clipShape(_:style:)`](https://developer.apple.com/documentation/swiftui/view/clipshape(_:style:)), or `.background(_, in: .rect(cornerRadius:))` |
| `Section(header:)` | [`Section("…")`](https://developer.apple.com/documentation/swiftui/section) or `Section { … } header: { … }` |
| `.navigationBarLeading`, `.navigationBarTrailing` | [`.topBarLeading`, `.topBarTrailing`](https://developer.apple.com/documentation/swiftui/toolbaritemplacement/topbartrailing) |
| `PreviewProvider` | `#Preview` |

## Apple's references
**Tutorials**
- [Develop in Swift](https://developer.apple.com/tutorials/develop-in-swift): maintained, today's SwiftUI and Liquid Glass. Read first.
- [App Dev Training](https://developer.apple.com/tutorials/app-dev-training): Scrumdinger (SwiftUI) and Today (UIKit lists). The patterns, not every spelling. Its chapters are linked above; [Adopting collection views](https://developer.apple.com/tutorials/app-dev-training/adopting-collection-views) covers UIKit lists.
- Reading them with tools: the pages render in the browser, so fetch their DocC JSON at `https://developer.apple.com/tutorials/data/tutorials/app-dev-training/<chapter>.json`.

**Style protocols and environment values**
- [`LabelStyle`](https://developer.apple.com/documentation/swiftui/labelstyle), [`GroupBoxStyle`](https://developer.apple.com/documentation/swiftui/groupboxstyle), [`ButtonStyle`](https://developer.apple.com/documentation/swiftui/buttonstyle), [`PrimitiveButtonStyle`](https://developer.apple.com/documentation/swiftui/primitivebuttonstyle)
- [`controlSize(_:)`](https://developer.apple.com/documentation/swiftui/view/controlsize(_:)), [`backgroundStyle(_:)`](https://developer.apple.com/documentation/swiftui/view/backgroundstyle(_:))

**The tab bar** (`app-structure.md`; ForgeUI wraps each in `Kit/Adaptations.swift`)
- [`TabRole.search`](https://developer.apple.com/documentation/swiftui/tabrole/search), [`tabViewSearchActivation(_:)`](https://developer.apple.com/documentation/swiftui/view/tabviewsearchactivation(_:)), [`tabBarMinimizeBehavior(_:)`](https://developer.apple.com/documentation/swiftui/view/tabbarminimizebehavior(_:)), [`tabViewBottomAccessory(isEnabled:content:)`](https://developer.apple.com/documentation/swiftui/view/tabviewbottomaccessory(isenabled:content:))

**Human Interface Guidelines** (the pages behind `ui-rules.md`)
- [Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars) (rules 4, 6, 11), [Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets) (rules 15, 16), [Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables) (rule 51), [Materials](https://developer.apple.com/design/human-interface-guidelines/materials) (rule 33), [Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields) (rule 11), [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility) (rules 41–45)

**Not to copy from the tutorials**
- Sample data read by the shipped app's root, or behind `#if DEBUG`.
- Cells that look rows up by index, and titles used as identifiers.
- Mutable `static var` sample data, which Swift 6's concurrency checking rejects.
- The deprecated spellings above, which some chapters still use.
