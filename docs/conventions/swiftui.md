---
paths:
  - "{App,Gallery}/Sources/**/*.swift"
  - "Extensions/**/*.swift"
  - "Packages/{ForgeUI,ModelViewer,CaptureKit,LiveActivityShared}/Sources/**/*.swift"
---

# How we write SwiftUI

**Status:** Current ([#245](https://github.com/h3ckman/forge-ios/issues/245), [#260](https://github.com/h3ckman/forge-ios/issues/260), [#310](https://github.com/h3ckman/forge-ios/issues/310), [h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439)) · **Updated:** 2026-12-24 · **Part of:** forge D-63; the research behind it is forge `docs/research/apple-tutorials.md`

Cite them as SWIFTUI-n: one series across this page and the three below. Numbers never change: a retired rule keeps its number and says so, and a new rule takes the next number after the highest in the four. Each rule ends with the check that covers it; "Review" means a person looks in the PR. Each rule's examples, reasons and Apple sources are in [`reference/swiftui.md`](reference/swiftui.md), under its number.

How to read these rules: [*How to use this page*](reference/swiftui.md#how-to-use-this-page).
Apple's tutorials, samples and API pages behind them: [*Apple's references*](reference/swiftui.md#apples-references).

## The SwiftUI rulebooks
- This page: files and previews, data flow, extending SwiftUI and spellings (SWIFTUI-1–17).
- [`swiftui-layout.md`](swiftui-layout.md): stacks, layout, lists and cards (SWIFTUI-18–39).
- [`swiftui-navigation.md`](swiftui-navigation.md): navigation, toolbars, search, sheets and editing (SWIFTUI-40–62).
- [`swiftui-style.md`](swiftui-style.md): theming, glass, symbols, motion and accessibility (SWIFTUI-63–87).

## Files and previews

### 1. One type per file
Named after it; views end in `View`, and extensions go in `Type+Purpose.swift`. [More](reference/swiftui.md#swiftui-1)
**Check:** Review.

### 2. Sample data is a static on the model
`static let sampleData`, immutable (`let`, never `static var`), and kept out of what the shipped app reads.
**Check:** The compiler rejects a mutable `static var` that isn't isolated to an actor (Swift 6); Review for sample data the shipped app reads.

### 3. Every app view has previews
A `#Preview` for every app view, and for a screen one at each layout class and at a large accessibility text size, bindings from `@Previewable @State`; a kit view's Gallery entry is its preview, so `#Preview` is optional in ForgeUI. [More](reference/swiftui.md#swiftui-3)
**Check:** Review: a new or changed app view without its previews.

### 4. Sample stores come from a `PreviewModifier`
Exposed as a trait (`#Preview(traits: .sampleLibrary)`), with in-memory stores, never the real iCloud folder or the app's own defaults; the Gallery's stores too. [More](reference/swiftui.md#swiftui-4)
**Check:** Review.

## Data flow
Views never reach for `.shared`: [SWIFT-7](swift.md#7-views-never-reach-for-shared).

### 5. One source of truth per value
`@State private` where it's owned, `@Binding` for a child that writes, a plain `let` for one that only reads. [More](reference/swiftui.md#swiftui-5)
**Check:** Review.

### 6. Reference models are `@Observable` classes
Owned by `@State`, handed down with `.environment(_:)`, read with `@Environment(Model.self)`, written through `@Bindable`; never `ObservableObject`, `@StateObject` or `@Published` (our rule). [More](reference/swiftui.md#swiftui-6)
**Check:** The spelling lint, `SourceLintTests.noOldSpellings` (`ObservableObject`), in ForgeUI and the Gallery, and the repo check's `rules` check (`scripts/check.repo.sh`) in `App/`, `Extensions/` and the other UI packages.

### 7. Options are environment values
Declared with `@Entry` and read by the styles that need them, never threaded through every view; per-child options in our containers are container values. [More](reference/swiftui.md#swiftui-7)
**Check:** Review.

### 8. Per-window state is `@SceneStorage`
Such as the selected tab and a stack's path; the app adopts it in Phase 1. [More](reference/swiftui.md#swiftui-8)
**Check:** Review.

## Extending SwiftUI
How the kit changes a control without replacing it ([UI-49](ui-structure.md#49-extend-a-native-control-before-building-one)).

### 9. Style protocols with short forms
`ButtonStyle` for a look, `PrimitiveButtonStyle` for a look and its interaction, which runs the action with `configuration.trigger()`. [More](reference/swiftui.md#swiftui-9)
**Check:** Review; `RegistryTests.everyPublicStyleHasAnEntry`.

### 10. Build on the current style
With `Toggle(configuration)`, `ProgressView(configuration)` and their kin. [More](reference/swiftui.md#swiftui-10)
**Check:** Review.

### 11. Read the environment and keep the configuration
A style takes `.tint`, `controlSize` and `isEnabled` from the environment, never a parameter, and keeps `configuration.label` in the accessibility tree. [More](reference/swiftui.md#swiftui-11)
**Check:** Review: a style parameter for the tint, a size or enabled.

### 12. A control with a Picker's shape is a container of ours
`PickerStyle`, `TextFieldStyle`, `ListStyle` and `TabViewStyle` have no public `makeBody`, so these style protocols are closed to us.
**Check:** Review.

### 13. Containers take content
`@ViewBuilder` content read with `ForEach(subviews:)` or `Group(subviews:)`, per-item options as `ContainerValues`, selection from the caller's `.tag`. [More](reference/swiftui.md#swiftui-13)
**Check:** Review: a container that takes an array of items instead of content.

### 14. Modifiers don't branch
No `if` or `switch` inside a modifier (two copies, state resets): fold the condition into the arguments; a branch inside an overlay is fine. [More](reference/swiftui.md#swiftui-14)
**Check:** `SourceLintTests.noAppearanceBranches`, for a branch on a tint or color scheme in ForgeUI and the Gallery; Review for the rest.

### 15. `AnyView` only at a real type-erasure boundary
Such as the Gallery's registry; rows are `@ViewBuilder` content. [More](reference/swiftui.md#swiftui-15)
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
Never a spelling from the table's left column: write its right column. Swift Charts' own `cornerRadius(_:style:)` on a mark is current and stays.
**Check:** The build, for hard deprecations (errors in ForgeUI and the Gallery, UI-13); the spelling lint, `SourceLintTests.noOldSpellings`, for the rest in ForgeUI and the Gallery, and the repo check's `rules` check (`scripts/check.repo.sh`) in `App/`, `Extensions/` and the other UI packages.
