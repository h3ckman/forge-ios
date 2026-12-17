---
paths:
  - "{App,Gallery}/Sources/**/*.swift"
  - "Extensions/**/*.swift"
  - "Packages/{ForgeUI,ModelViewer,CaptureKit,LiveActivityShared}/Sources/**/*.swift"
---

# How we write SwiftUI

**Status:** Current ([#245](https://github.com/h3ckman/forge-ios/issues/245), [#260](https://github.com/h3ckman/forge-ios/issues/260)) · **Updated:** 2026-12-16 · **Part of:** forge D-63; the research behind it is forge `docs/research/apple-tutorials.md`

The conventions Apple teaches, written in today's APIs, as short rules with the Apple page behind each one. Where a line is our own choice and Apple has no rule for it, it says so. ForgeUI and the Gallery follow them once Phase 0c is done; the app's own screens catch up in Phase 1 (decision C8).

## How to use this page
- Read it before UI work, with [`conventions/ui.md`](ui.md): the rules say what people see; this page says how the SwiftUI is written.
- Read this page as the rules are read ([`conventions/ui.md`](ui.md) UI-52): how a thing is built is exact; a look where Apple is loose is chosen within what Apple's current apps do, with the example named.
- When a rule here and a tutorial disagree on a spelling, this page and Apple's API documentation win: the tutorials lag the SDK.
- Apple's references are listed at the end. Develop in Swift is the current tutorial; App Dev Training is for its patterns; the old Landmarks *tutorial* (Introducing SwiftUI) is history only, while the current Landmarks *sample* teaches Liquid Glass.

## The SwiftUI rulebooks
- [`swiftui-layout.md`](swiftui-layout.md): stacks, layout, lists and cards.
- [`swiftui-navigation.md`](swiftui-navigation.md): navigation, toolbars, search, sheets and editing.
- [`swiftui-style.md`](swiftui-style.md): theming, glass, symbols, motion and accessibility.

## Files and previews
- **One type per file,** named after it; views end in `View`. Extensions go in `Type+Purpose.swift` (`Project+Sample.swift`). ([Navigating the sample project](https://developer.apple.com/tutorials/app-dev-training/navigating-the-sample-project))
- **Sample data is a static on the model** (`static let sampleData`), immutable (`let`, never `static var`), and kept out of what the shipped app reads.
- **Every app view has a `#Preview`.** A binding comes from `@Previewable @State`; a pushed view's preview wraps it in a `NavigationStack`. A kit view's preview is its Gallery entry, which shows every variant at every layout class, so `#Preview` is optional in ForgeUI. ([Previews in Xcode](https://developer.apple.com/documentation/swiftui/previews-in-xcode))
- **Sample stores come from a `PreviewModifier`** exposed as a trait (`#Preview(traits: .sampleLibrary)`), with in-memory stores, never the real iCloud folder or the app's own defaults. The Gallery's stores come the same way. ([PreviewModifier](https://developer.apple.com/documentation/swiftui/previewmodifier))

## Data flow
- **One source of truth per value:** `@State private` where it's owned, `@Binding` for a child that writes, a plain `let` for one that only reads. ([Managing data flow between views](https://developer.apple.com/tutorials/app-dev-training/managing-data-flow-between-views))
- **Reference models are `@Observable` classes,** owned by `@State` in their owner, handed down with `.environment(_:)` and read with `@Environment(Model.self)`; children write through `@Bindable`. Never `ObservableObject`, `@StateObject` or `@Published`: Apple doesn't deprecate them, so this is our rule, and the spelling lint catches it. ([Making classes observable](https://developer.apple.com/tutorials/app-dev-training/making-classes-observable), [Managing model data in your app](https://developer.apple.com/documentation/swiftui/managing-model-data-in-your-app))
- **Views never reach for `.shared`** ([SWIFT-7](swift.md#7-views-never-reach-for-shared)).
- **Options are environment values,** declared with `@Entry` and read by the styles that need them, not parameters threaded through every view. Per-child options inside a container of ours are container values. ([EnvironmentValues](https://developer.apple.com/documentation/swiftui/environmentvalues), [Entry()](https://developer.apple.com/documentation/swiftui/entry()), [ContainerValues](https://developer.apple.com/documentation/swiftui/containervalues))
- **Per-window state, such as the selected tab and a stack's path, is `@SceneStorage`;** the app adopts it in Phase 1. ([SceneStorage](https://developer.apple.com/documentation/swiftui/scenestorage))

## Extending SwiftUI
How the kit changes a control without replacing it (UI-49).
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

Our own rules, which Apple doesn't deprecate: `ObservableObject` (the lint catches it) and `NavigationLink(destination:)` (a review catches it), in *Data flow* above and [`swiftui-navigation.md`](swiftui-navigation.md).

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

**The tab bar** (`app/navigation.md`; ForgeUI wraps each in `Kit/Adaptations.swift`)
- [`TabRole.search`](https://developer.apple.com/documentation/swiftui/tabrole/search), [`tabViewSearchActivation(_:)`](https://developer.apple.com/documentation/swiftui/view/tabviewsearchactivation(_:)), [`tabBarMinimizeBehavior(_:)`](https://developer.apple.com/documentation/swiftui/view/tabbarminimizebehavior(_:)), [`tabViewBottomAccessory(isEnabled:content:)`](https://developer.apple.com/documentation/swiftui/view/tabviewbottomaccessory(isenabled:content:))

**Human Interface Guidelines** (the pages behind `conventions/ui.md`; each rule links its own)
- [Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars), [Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets), [Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars), [Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables), [Materials](https://developer.apple.com/design/human-interface-guidelines/materials), [Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields), [Layout](https://developer.apple.com/design/human-interface-guidelines/layout), [Motion](https://developer.apple.com/design/human-interface-guidelines/motion), [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)

**Not to copy from the tutorials**
- Sample data read by the shipped app's root, or behind `#if DEBUG`.
- Cells that look rows up by index, and titles used as identifiers.
- Mutable `static var` sample data, which Swift 6's concurrency checking rejects.
- A sheet built inline in its presenter (Creating the edit view does this; Updating app data moves it into its own view).
- The deprecated spellings above, which some chapters still use.
