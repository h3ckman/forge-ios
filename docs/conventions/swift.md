---
paths:
  - "**/*.swift"
---

# How we write Swift

**Status:** Current · **Updated:** 2026-12-23 · [h3ckman/forge-ios#297](https://github.com/h3ckman/forge-ios/issues/297), [h3ckman/forge-ios#388](https://github.com/h3ckman/forge-ios/issues/388), [h3ckman/forge-ios#428](https://github.com/h3ckman/forge-ios/issues/428)

The rules for every `.swift` file and `Package.swift` in forge-ios: concurrency, where state lives, strings, accessibility ids and what Release builds leave out. How SwiftUI views are written is [`swiftui.md`](swiftui.md) (SWIFTUI-n); what people see is [`ui.md`](ui.md) (UI-n). Cite these rules as `SWIFT-n`. Numbers never change: a retired rule keeps its number and says so, and a new rule takes the next number. Each rule ends with the check that covers it; "Review" means a person looks in the PR.

## Concurrency

### 1. Swift 6, complete checking, isolation written out
Every target builds in the Swift 6 language mode with complete concurrency checking. There's no default isolation, so a type or function that needs the main actor says `@MainActor`.
**Check:** `Config/Base.xcconfig` (`SWIFT_VERSION`, `SWIFT_STRICT_CONCURRENCY`) and each `Package.swift`'s tools version; the compiler.

### 2. UI models are `@MainActor @Observable final class`
A model a view reads is an `@Observable` class, isolated to the main actor and final. How views own and pass it is [SWIFTUI-6](swiftui.md#6-reference-models-are-observable-classes).
Examples: `App/Sources/Printer/PrinterStore.swift:10`, `Packages/CaptureKit/Sources/CaptureKit/LiveCamera.swift:22`, `Gallery/Sources/Shell/GalleryRoot.swift:153`.
**Check:** Review.

### 3. Heavy work leaves the main actor with `Sendable` values
Meshing, decoding and other work that takes long runs off the main actor, given only `Sendable` values; the result is assigned back on the main actor. Write it as a `nonisolated` async function marked `@concurrent` (Swift 6.2); a one-off closure uses `Task.detached` and awaits its `value`. Examples: [`guides/swift-examples.md`](../guides/swift-examples.md#swift-3).
**Why:** the main actor draws the UI; a slow call there freezes it.
**Check:** Review.

### 4. `MainActor.assumeIsolated` only where Apple calls on main
Use it only inside a callback Apple documents as delivered on the main thread: an observer on `queue: .main`, a delegate method UIKit or AuthenticationServices calls on main. Anywhere else, hop with `await`.
Examples: `App/Sources/Projects/ProjectsStore.swift:66`, `Packages/CaptureKit/Sources/CaptureKit/ARCamera.swift:399`, `Packages/CatalogKit/Sources/CatalogKitApple/SiteSignInApple.swift:92`.
**Check:** Review.

### 5. `@unchecked Sendable` names what makes it safe
Every `@unchecked Sendable` type says, in a comment above it or on its stored state, which lock or queue guards it, or why it needs none (only `let`s of thread-safe types, an Apple type that is thread-safe but not marked `Sendable`). Examples: [`guides/swift-examples.md`](../guides/swift-examples.md#swift-5).
**Why:** `@unchecked` turns off the compiler's race check; the comment is what a reviewer checks instead.
**Check:** `git grep -n -B2 '@unchecked Sendable' -- '*.swift'`, against #305's list; Review.

### 6. `DispatchQueue` only where an API needs one
Use a `DispatchQueue` only where an Apple API takes one (AVFoundation, Network, a delegate queue), or as a private serial queue for blocking I/O, or as `DispatchQueue.main.async` to run after the current run-loop turn (after the frame commits), which Swift concurrency has no equivalent for; say why in a one-line comment. Everything else is Swift concurrency. Examples: [`guides/swift-examples.md`](../guides/swift-examples.md#swift-6).
**Why:** `Task.yield()` on the main actor may resume within the same turn, before the frame is on screen.
**Check:** `SourceLintTests.noMainQueue` for `DispatchQueue.main` in ForgeUI and the Gallery, with each exception's reason in `LintAllowlist`, and the repo check's `rules` check (`scripts/check.repo.sh`) in `App/`, `Extensions/` and the other UI packages; `git grep -n DispatchQueue -- '*.swift'` for the rest; Review.

## State

### 7. Views never reach for `.shared`
A view gets its stores through the environment or its `init`, never from a singleton. The app passes its shared stores in once, at the root. App Intents, notifications and background work may use `.shared`, and so may immutable caches. Examples: [`guides/swift-examples.md`](../guides/swift-examples.md#swift-7).
**Why:** a view that reads a singleton can't be previewed or snapshot-tested with sample data.
**Check:** `git grep -n '\.shared' -- 'App/Sources/**/*View.swift'`, against #307's list; Review.

## Strings

### 8. The English text is the key
User-facing text is written in English in the source and looked up in the String Catalog, never typed into a view any other way. In a view, `Text("…")` and other `LocalizedStringKey` initializers. Outside a view, `String(localized:comment:)`, with a comment that says where the text appears. In a package, add `bundle: .module`. The screens rebuilt in the overhaul's Phase 2 name a table per area (`tableName:` or `table:`: Create, Discover, Library, Plate, Search, and Shared for words across areas), each a catalog in `App/Resources/Strings/`; Phase 1's screens (the Printer tab, Settings, the welcome, help and problem reports), the Gallery and the extensions get theirs in forge's [`04-words`](https://github.com/h3ckman/forge/blob/main/docs/plans/ui-overhaul/04-words.md). Examples: [`guides/swift-examples.md`](../guides/swift-examples.md#swift-8).
**Check:** `SourceLintTests.noVerbatimTextInTheKit` for `Text(verbatim: "…")` with letters in ForgeUI, outside `#Preview` blocks and the DEBUG part of `#if DEBUG`; Review; Xcode's extraction fills the package and app catalogs.

## Accessibility

### 9. Accessibility ids are dotted kebab-case
An accessibility id is a dotted path of kebab-case segments, `<area>.<element>[.<detail>]`: `browse.see-all.models`. Ids are stable and never localized. A Gallery entry's ids come from `context.id(_:)`, which prefixes the entry's id; entry ids also name snapshot files, so don't change one lightly. Examples: [`guides/swift-examples.md`](../guides/swift-examples.md#swift-9).
**Check:** `git grep -n -E '(accessibilityIdentifier|context\.id)\("[^"]*[A-Z]' -- '*.swift'`, against #308's list.

## Builds

### 10. A preview that uses Debug-only code is Debug-only
Code that exists only for previews (a sample model, an `init(preview…)`) sits inside `#if DEBUG`, so it never ships, and every `#Preview` that names it sits inside `#if DEBUG` with it. A preview outside one compiles in Release too, where that code is gone.
Example: `Extensions/Share/Sources/ShareView.swift`'s previews, with `ShareModel(previewPhase:)` in `Extensions/Share/Sources/ShareViewController.swift`.
**Why:** Debug builds and tests don't compile the Release configuration, so the fault shows only when an archive fails ([h3ckman/forge-ios#388](https://github.com/h3ckman/forge-ios/issues/388)).
**Check:** `PreviewDebugLintTests` (`App/Tests`, in the `Unit` plan) for every `#Preview` in `App/Sources` and `Extensions/` that names a function, property, type or initializer label declared only inside `#if DEBUG`; a Release archive ([`app/size.md`](../app/size.md)).
