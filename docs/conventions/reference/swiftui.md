# How we write SwiftUI: the reference

**Status:** Current · **Updated:** 2026-12-24 · [h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439)

The examples, reasons and Apple sources behind the rules in [`swiftui.md`](../swiftui.md), one heading per rule that has more to say. The rules, their numbers and their checks live only there.

## What these rules are
The conventions Apple teaches, written in today's APIs, as short rules with the Apple page behind each one. Where a rule is our own choice and Apple has no rule for it, it says so. ForgeUI and the Gallery follow them; the app's own screens catch up in Phase 1 (decision C8).

## How to use this page
- Read it before UI work, with [`conventions/ui.md`](../ui.md): the UI rules say what people see; these say how the SwiftUI is written.
- Read these as the UI rules are read ([UI-52](../ui-structure.md#52-follow-apple-in-spirit)): how a thing is built is exact; a look where Apple is loose is chosen within what Apple's current apps do, with the example named.
- When a rule here and a tutorial disagree on a spelling, these rules and Apple's API documentation win: the tutorials lag the SDK.
- Apple's references are listed at the end. Develop in Swift is the current tutorial; App Dev Training is for its patterns; the old Landmarks *tutorial* (Introducing SwiftUI) is history only, while the current Landmarks *sample* teaches Liquid Glass.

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
- The deprecated spellings in [SWIFTUI-17's table](../swiftui.md#spellings), which some chapters still use.

## SWIFTUI-1
**One type per file** ([the rule](../swiftui.md#1-one-type-per-file))

Named after it; views end in `View`. Extensions go in `Type+Purpose.swift` (`Project+Sample.swift`). ([Navigating the sample project](https://developer.apple.com/tutorials/app-dev-training/navigating-the-sample-project))

## SWIFTUI-3
**Every app view has previews** ([the rule](../swiftui.md#3-every-app-view-has-previews))

A `#Preview` for every app view, and for a screen one at each layout class (compact, medium, expanded, large, compact height) and at a large accessibility text size. A binding comes from `@Previewable @State`; a pushed view's preview wraps it in a `NavigationStack`. A kit view's preview is its Gallery entry, which shows every variant at every layout class, so `#Preview` is optional in ForgeUI. Which classes also get a snapshot: [TEST-5](../testing.md#5-a-screen-is-snapshot-tested-where-it-branches). ([Previews in Xcode](https://developer.apple.com/documentation/swiftui/previews-in-xcode))

## SWIFTUI-4
**Sample stores come from a `PreviewModifier`** ([the rule](../swiftui.md#4-sample-stores-come-from-a-previewmodifier))

Exposed as a trait (`#Preview(traits: .sampleLibrary)`), with in-memory stores, never the real iCloud folder or the app's own defaults. The Gallery's stores come the same way. ([PreviewModifier](https://developer.apple.com/documentation/swiftui/previewmodifier))

## SWIFTUI-5
**One source of truth per value** ([the rule](../swiftui.md#5-one-source-of-truth-per-value))

`@State private` where it's owned, `@Binding` for a child that writes, a plain `let` for one that only reads. ([Update the UI with state](https://developer.apple.com/tutorials/develop-in-swift/update-the-ui-with-state), [Customize views with properties](https://developer.apple.com/tutorials/develop-in-swift/customize-views-with-properties), [Managing data flow between views](https://developer.apple.com/tutorials/app-dev-training/managing-data-flow-between-views))

## SWIFTUI-6
**Reference models are `@Observable` classes** ([the rule](../swiftui.md#6-reference-models-are-observable-classes))

Owned by `@State` in their owner, handed down with `.environment(_:)` and read with `@Environment(Model.self)`; children write through `@Bindable`. Never `ObservableObject`, `@StateObject` or `@Published`: Apple doesn't deprecate them, so this is our rule. ([Making classes observable](https://developer.apple.com/tutorials/app-dev-training/making-classes-observable), [Managing model data in your app](https://developer.apple.com/documentation/swiftui/managing-model-data-in-your-app))

## SWIFTUI-7
**Options are environment values** ([the rule](../swiftui.md#7-options-are-environment-values))

Declared with `@Entry` and read by the styles that need them, not parameters threaded through every view. Per-child options inside a container of ours are container values. ([EnvironmentValues](https://developer.apple.com/documentation/swiftui/environmentvalues), [Entry()](https://developer.apple.com/documentation/swiftui/entry()), [ContainerValues](https://developer.apple.com/documentation/swiftui/containervalues))

## SWIFTUI-8
**Per-window state is `@SceneStorage`** ([the rule](../swiftui.md#8-per-window-state-is-scenestorage))

Such as the selected tab and a stack's path; the app adopts it in Phase 1. ([SceneStorage](https://developer.apple.com/documentation/swiftui/scenestorage))

## SWIFTUI-9
**Style protocols with short forms** ([the rule](../swiftui.md#9-style-protocols-with-short-forms))

`ButtonStyle` for a look, `PrimitiveButtonStyle` for a look and its interaction (a hold, a long press), which runs the action with `configuration.trigger()`. ([Button](https://developer.apple.com/documentation/swiftui/button), [PrimitiveButtonStyle](https://developer.apple.com/documentation/swiftui/primitivebuttonstyle))

## SWIFTUI-10
**Build on the current style** ([the rule](../swiftui.md#10-build-on-the-current-style))

With `Toggle(configuration)`, `ProgressView(configuration)` and their kin. ([ToggleStyle](https://developer.apple.com/documentation/swiftui/togglestyle))

## SWIFTUI-11
**Read the environment and keep the configuration** ([the rule](../swiftui.md#11-read-the-environment-and-keep-the-configuration))

A style takes `.tint`, `controlSize` and `isEnabled` from the environment, never a parameter for them, and keeps `configuration.label` in the accessibility tree. ([TintShapeStyle](https://developer.apple.com/documentation/swiftui/tintshapestyle))

## SWIFTUI-13
**Containers take content** ([the rule](../swiftui.md#13-containers-take-content))

`@ViewBuilder` content read with `ForEach(subviews:)` or `Group(subviews:)`, per-item options as `ContainerValues`, selection from the caller's `.tag`. `RowsCard` and `HorizontalMenu` are the examples; the kit's other Picker-shaped pieces (`ChoiceList`, `FloatingModeSwitch`, `CaptureModeStrip`, `GlassToolPalette`, `SortPicker`) take content the same way. ([Creating custom container views](https://developer.apple.com/documentation/swiftui/creating-custom-container-views), [Group(subviews:transform:)](https://developer.apple.com/documentation/swiftui/group/init(subviews:transform:)), [ForEach(subviews:content:)](https://developer.apple.com/documentation/swiftui/foreach/init(subviews:content:)))

## SWIFTUI-14
**Modifiers don't branch** ([the rule](../swiftui.md#14-modifiers-dont-branch))

An `if` or `switch` inside a modifier makes two copies of the content, so state resets. Fold the condition into the arguments (`.redacted(reason: loading ? .placeholder : [])`); a branch inside an overlay is fine. ([Demystify SwiftUI](https://developer.apple.com/videos/play/wwdc2021/10022/))

## SWIFTUI-15
**`AnyView` only at a real type-erasure boundary** ([the rule](../swiftui.md#15-anyview-only-at-a-real-type-erasure-boundary))

Such as the Gallery's registry; rows are `@ViewBuilder` content. ([Demystify SwiftUI containers](https://developer.apple.com/videos/play/wwdc2024/10146/))
