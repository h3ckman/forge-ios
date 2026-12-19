---
paths:
  - "{App,Gallery}/Sources/**/*.swift"
  - "Extensions/**/*.swift"
  - "Packages/{ForgeUI,ModelViewer,CaptureKit,LiveActivityShared}/Sources/**/*.swift"
---

# How we write SwiftUI

**Status:** Current ([#245](https://github.com/h3ckman/forge-ios/issues/245), [#260](https://github.com/h3ckman/forge-ios/issues/260), [#310](https://github.com/h3ckman/forge-ios/issues/310)) · **Updated:** 2026-12-17 · **Part of:** forge D-63; the research behind it is forge `docs/research/apple-tutorials.md`

The conventions Apple teaches, written in today's APIs, as short rules with the Apple page behind each one. Where a rule is our own choice and Apple has no rule for it, it says so. ForgeUI and the Gallery follow them; the app's own screens catch up in Phase 1 (decision C8). Cite them as SWIFTUI-n: one series across this page and the three below. Numbers never change: a retired rule keeps its number and says so, and a new rule takes the next number after the highest in the four. Each rule ends with the check that covers it; "Review" means a person looks in the PR.

## How to use this page
- Read it before UI work, with [`conventions/ui.md`](ui.md): the UI rules say what people see; these say how the SwiftUI is written.
- Read these as the UI rules are read ([UI-52](ui-structure.md#52-follow-apple-in-spirit)): how a thing is built is exact; a look where Apple is loose is chosen within what Apple's current apps do, with the example named.
- When a rule here and a tutorial disagree on a spelling, these rules and Apple's API documentation win: the tutorials lag the SDK.
- Apple's references are listed at the end. Develop in Swift is the current tutorial; App Dev Training is for its patterns; the old Landmarks *tutorial* (Introducing SwiftUI) is history only, while the current Landmarks *sample* teaches Liquid Glass.

## The SwiftUI rulebooks
- This page: files and previews, data flow, extending SwiftUI and spellings (SWIFTUI-1–17).
- [`swiftui-layout.md`](swiftui-layout.md): stacks, layout, lists and cards (SWIFTUI-18–39).
- [`swiftui-navigation.md`](swiftui-navigation.md): navigation, toolbars, search, sheets and editing (SWIFTUI-40–62).
- [`swiftui-style.md`](swiftui-style.md): theming, glass, symbols, motion and accessibility (SWIFTUI-63–87).

## Files and previews

### 1. One type per file
Named after it; views end in `View`. Extensions go in `Type+Purpose.swift` (`Project+Sample.swift`). ([Navigating the sample project](https://developer.apple.com/tutorials/app-dev-training/navigating-the-sample-project))
**Check:** Review.

### 2. Sample data is a static on the model
`static let sampleData`, immutable (`let`, never `static var`), and kept out of what the shipped app reads.
**Check:** The compiler rejects a mutable `static var` that isn't isolated to an actor (Swift 6); Review for sample data the shipped app reads.

### 3. Every app view has previews
A `#Preview` for every app view, and for a screen one at each layout class (compact, medium, expanded, large, compact height) and at a large accessibility text size. A binding comes from `@Previewable @State`; a pushed view's preview wraps it in a `NavigationStack`. A kit view's preview is its Gallery entry, which shows every variant at every layout class, so `#Preview` is optional in ForgeUI. Which classes also get a snapshot: [TEST-5](testing.md#5-a-screen-is-snapshot-tested-where-it-branches). ([Previews in Xcode](https://developer.apple.com/documentation/swiftui/previews-in-xcode))
**Check:** Review: a new or changed app view without its previews.

### 4. Sample stores come from a `PreviewModifier`
Exposed as a trait (`#Preview(traits: .sampleLibrary)`), with in-memory stores, never the real iCloud folder or the app's own defaults. The Gallery's stores come the same way. ([PreviewModifier](https://developer.apple.com/documentation/swiftui/previewmodifier))
**Check:** Review.

## Data flow
Views never reach for `.shared`: [SWIFT-7](swift.md#7-views-never-reach-for-shared).

### 5. One source of truth per value
`@State private` where it's owned, `@Binding` for a child that writes, a plain `let` for one that only reads. ([Update the UI with state](https://developer.apple.com/tutorials/develop-in-swift/update-the-ui-with-state), [Customize views with properties](https://developer.apple.com/tutorials/develop-in-swift/customize-views-with-properties), [Managing data flow between views](https://developer.apple.com/tutorials/app-dev-training/managing-data-flow-between-views))
**Check:** Review.

### 6. Reference models are `@Observable` classes
Owned by `@State` in their owner, handed down with `.environment(_:)` and read with `@Environment(Model.self)`; children write through `@Bindable`. Never `ObservableObject`, `@StateObject` or `@Published`: Apple doesn't deprecate them, so this is our rule. ([Making classes observable](https://developer.apple.com/tutorials/app-dev-training/making-classes-observable), [Managing model data in your app](https://developer.apple.com/documentation/swiftui/managing-model-data-in-your-app))
**Check:** The spelling lint, `SourceLintTests.noOldSpellings` (`ObservableObject`), in ForgeUI and the Gallery, and the repo check's `rules` check (`scripts/check.repo.sh`) in `App/`, `Extensions/` and the other UI packages.

### 7. Options are environment values
Declared with `@Entry` and read by the styles that need them, not parameters threaded through every view. Per-child options inside a container of ours are container values. ([EnvironmentValues](https://developer.apple.com/documentation/swiftui/environmentvalues), [Entry()](https://developer.apple.com/documentation/swiftui/entry()), [ContainerValues](https://developer.apple.com/documentation/swiftui/containervalues))
**Check:** Review.

### 8. Per-window state is `@SceneStorage`
Such as the selected tab and a stack's path; the app adopts it in Phase 1. ([SceneStorage](https://developer.apple.com/documentation/swiftui/scenestorage))
**Check:** Review.

## Extending SwiftUI
How the kit changes a control without replacing it ([UI-49](ui-structure.md#49-extend-a-native-control-before-building-one)).

### 9. Style protocols with short forms
`ButtonStyle` for a look, `PrimitiveButtonStyle` for a look and its interaction (a hold, a long press), which runs the action with `configuration.trigger()`. ([Button](https://developer.apple.com/documentation/swiftui/button), [PrimitiveButtonStyle](https://developer.apple.com/documentation/swiftui/primitivebuttonstyle))
**Check:** Review; `RegistryTests.everyPublicStyleHasAnEntry`.

### 10. Build on the current style
With `Toggle(configuration)`, `ProgressView(configuration)` and their kin. ([ToggleStyle](https://developer.apple.com/documentation/swiftui/togglestyle))
**Check:** Review.

### 11. Read the environment and keep the configuration
A style takes `.tint`, `controlSize` and `isEnabled` from the environment, never a parameter for them, and keeps `configuration.label` in the accessibility tree. ([TintShapeStyle](https://developer.apple.com/documentation/swiftui/tintshapestyle))
**Check:** Review: a style parameter for the tint, a size or enabled.

### 12. A control with a Picker's shape is a container of ours
`PickerStyle`, `TextFieldStyle`, `ListStyle` and `TabViewStyle` have no public `makeBody`, so these style protocols are closed to us.
**Check:** Review.

### 13. Containers take content
`@ViewBuilder` content read with `ForEach(subviews:)` or `Group(subviews:)`, per-item options as `ContainerValues`, selection from the caller's `.tag`. `RowsCard` and `HorizontalMenu` are the examples; the kit's other Picker-shaped pieces (`ChoiceList`, `FloatingModeSwitch`, `CaptureModeStrip`, `GlassToolPalette`, `SortPicker`) take content the same way. ([Creating custom container views](https://developer.apple.com/documentation/swiftui/creating-custom-container-views), [Group(subviews:transform:)](https://developer.apple.com/documentation/swiftui/group/init(subviews:transform:)), [ForEach(subviews:content:)](https://developer.apple.com/documentation/swiftui/foreach/init(subviews:content:)))
**Check:** Review: a container that takes an array of items instead of content.

### 14. Modifiers don't branch
An `if` or `switch` inside a modifier makes two copies of the content, so state resets. Fold the condition into the arguments (`.redacted(reason: loading ? .placeholder : [])`); a branch inside an overlay is fine. ([Demystify SwiftUI](https://developer.apple.com/videos/play/wwdc2021/10022/))
**Check:** `SourceLintTests.noAppearanceBranches`, for a branch on a tint or color scheme in ForgeUI and the Gallery; Review for the rest.

### 15. `AnyView` only at a real type-erasure boundary
Such as the Gallery's registry; rows are `@ViewBuilder` content. ([Demystify SwiftUI containers](https://developer.apple.com/videos/play/wwdc2024/10146/))
**Check:** Review: `git grep -n AnyView -- '*.swift'`.

### 16. Types nested in a generic view are hoisted
To the top level with a typealias, as Apple hoists `NavigationSplitViewVisibility`, so callers never write `View<AnyView>.Style`.
**Check:** Review.

## Spellings
Apple's docs mark the left column deprecated. Most are soft deprecations the compiler doesn't flag, so "deprecations fail the build" catches only the hard ones; the spelling lint catches the rest.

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
| `SwitchToggleStyle(tint:)` | [`.tint(_:)`](https://developer.apple.com/documentation/swiftui/view/tint(_:)) on the toggle ([deprecated in iOS 27.3](https://developer.apple.com/documentation/swiftui/switchtogglestyle/init(tint:)): Apple's docs; soft-deprecated in the iOS 27.2 SDK) |
| `NavigationLink` with a destination view: `init(destination: Destination, label:)`, `init(_ titleKey: LocalizedStringKey, destination: Destination)` and `init(_ title: some StringProtocol, destination: Destination)` (deprecated in iOS 27.3: Apple's docs; soft-deprecated in the iOS 27.2 SDK, "Pass a closure as the destination") | [`NavigationLink(value:)`](https://developer.apple.com/documentation/swiftui/navigationlink) with `navigationDestination(for:)` (SWIFTUI-41). Apple's other replacement, the closure forms (`init(destination: () -> Destination, label:)` and the title-and-closure ones), is current, but SWIFTUI-41 rules it out too |

Our own rules, wider than Apple's deprecations: `ObservableObject` (SWIFTUI-6; Apple doesn't deprecate it; the lint catches it) and `NavigationLink`'s closure form (SWIFTUI-41; current in Apple's docs; a review catches it, while the lint catches the deprecated destination-view overloads above).

### 17. Never a spelling from the left column
Write the right column of the table above. Swift Charts' own `cornerRadius(_:style:)` on a mark is current and stays.
**Check:** The build, for hard deprecations (errors in ForgeUI and the Gallery, UI-13); the spelling lint, `SourceLintTests.noOldSpellings`, for the rest in ForgeUI and the Gallery, and the repo check's `rules` check (`scripts/check.repo.sh`) in `App/`, `Extensions/` and the other UI packages.

## Apple's references
**Tutorials and samples**
- [Develop in Swift](https://developer.apple.com/tutorials/develop-in-swift): maintained, today's SwiftUI and SwiftData, with no deprecated spellings in the chapters we cite. Read first. It names Liquid Glass but doesn't teach its API; the glass sources are below.
- [App Dev Training](https://developer.apple.com/tutorials/app-dev-training): Scrumdinger (SwiftUI) and Today (UIKit lists). The patterns, not every spelling: it's written for Xcode 16, and some chapters keep the spellings in SWIFTUI-17's table. Its chapters are linked in the rules; [Adopting collection views](https://developer.apple.com/tutorials/app-dev-training/adopting-collection-views) covers UIKit lists.
- [Landmarks: Building an app with Liquid Glass](https://developer.apple.com/documentation/swiftui/landmarks-building-an-app-with-liquid-glass): Apple's current sample. The old [Introducing SwiftUI](https://developer.apple.com/tutorials/swiftui) tutorial, also Landmarks, is history only.
- Reading them with tools: the pages render in the browser, so fetch their DocC JSON at `https://developer.apple.com/tutorials/data/tutorials/<course>/<chapter>.json` (`develop-in-swift` or `app-dev-training`).

**Liquid Glass**
- [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass), [Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views), WWDC25 [Meet Liquid Glass](https://developer.apple.com/videos/play/wwdc2025/219/)

**Style protocols, containers and environment values**
- [`LabelStyle`](https://developer.apple.com/documentation/swiftui/labelstyle), [`GroupBoxStyle`](https://developer.apple.com/documentation/swiftui/groupboxstyle), [`ButtonStyle`](https://developer.apple.com/documentation/swiftui/buttonstyle), [`PrimitiveButtonStyle`](https://developer.apple.com/documentation/swiftui/primitivebuttonstyle), [`ToggleStyle`](https://developer.apple.com/documentation/swiftui/togglestyle)
- [Creating custom container views](https://developer.apple.com/documentation/swiftui/creating-custom-container-views), [`ContainerValues`](https://developer.apple.com/documentation/swiftui/containervalues)
- [`controlSize(_:)`](https://developer.apple.com/documentation/swiftui/view/controlsize(_:)), [`backgroundStyle(_:)`](https://developer.apple.com/documentation/swiftui/view/backgroundstyle(_:))

**The tab bar** (`app/navigation.md`; ForgeUI wraps each in `Kit/Adaptations.swift`)
- [`TabRole.search`](https://developer.apple.com/documentation/swiftui/tabrole/search), [`tabViewSearchActivation(_:)`](https://developer.apple.com/documentation/swiftui/view/tabviewsearchactivation(_:)), [`tabBarMinimizeBehavior(_:)`](https://developer.apple.com/documentation/swiftui/view/tabbarminimizebehavior(_:)), [`tabViewBottomAccessory(isEnabled:content:)`](https://developer.apple.com/documentation/swiftui/view/tabviewbottomaccessory(isenabled:content:))

**Human Interface Guidelines** (the pages behind the UI rules; each rule links its own)
- [Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars), [Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets), [Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars), [Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables), [Materials](https://developer.apple.com/design/human-interface-guidelines/materials), [Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields), [Layout](https://developer.apple.com/design/human-interface-guidelines/layout), [Motion](https://developer.apple.com/design/human-interface-guidelines/motion), [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)

**Not to copy from the tutorials**
- Sample data read by the shipped app's root (Scrumdinger's `ScrumdingerApp`), or behind `#if DEBUG`.
- Cells that look rows up by index, and titles used as identifiers (Today's first list).
- Mutable `static var` sample data, which Swift 6's concurrency checking rejects (Today's `Reminder`; Scrumdinger's is a `static let` now).
- A sheet built inline in its presenter (Creating the edit view does this; Updating app data moves it into its own view).
- A contrast color named `accentColor` (Scrumdinger's `Theme`; SWIFTUI-65).
- The deprecated spellings above, which some chapters still use.
