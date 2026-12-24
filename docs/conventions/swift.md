---
paths:
  - "**/*.swift"
---

# How we write Swift

**Status:** Current · **Updated:** 2026-12-24 · [h3ckman/forge-ios#297](https://github.com/h3ckman/forge-ios/issues/297), [h3ckman/forge-ios#388](https://github.com/h3ckman/forge-ios/issues/388), [h3ckman/forge-ios#428](https://github.com/h3ckman/forge-ios/issues/428), [h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439)

How SwiftUI views are written is [`swiftui.md`](swiftui.md) (SWIFTUI-n); what people see is [`ui.md`](ui.md) (UI-n). Cite these rules as `SWIFT-n`. Numbers never change: a retired rule keeps its number and says so, and a new rule takes the next number. Each rule ends with the check that covers it; "Review" means a person looks in the PR. Each rule's examples, reasons and Apple sources are in [`reference/swift.md`](reference/swift.md), under its number.

## Concurrency

### 1. Swift 6, complete checking, isolation written out
Every target builds in the Swift 6 language mode with complete concurrency checking. There's no default isolation, so a type or function that needs the main actor says `@MainActor`.
**Check:** `Config/Base.xcconfig` (`SWIFT_VERSION`, `SWIFT_STRICT_CONCURRENCY`) and each `Package.swift`'s tools version; the compiler.

### 2. UI models are `@MainActor @Observable final class`
A model a view reads is an `@Observable` class, isolated to the main actor and final; how views own and pass it is [SWIFTUI-6](swiftui.md#6-reference-models-are-observable-classes). [More](reference/swift.md#swift-2)
**Check:** Review.

### 3. Heavy work leaves the main actor with `Sendable` values
Meshing, decoding and other long work runs off the main actor, given only `Sendable` values, as a `nonisolated` async function marked `@concurrent` (or, for a one-off closure, a `Task.detached` whose `value` is awaited), and its result is assigned back on the main actor. [More](reference/swift.md#swift-3)
**Check:** Review.

### 4. `MainActor.assumeIsolated` only where Apple calls on main
Use it only inside a callback Apple documents as delivered on the main thread (an observer on `queue: .main`, a delegate method UIKit or AuthenticationServices calls on main); anywhere else, hop with `await`. [More](reference/swift.md#swift-4)
**Check:** Review.

### 5. `@unchecked Sendable` names what makes it safe
Every `@unchecked Sendable` type says, in a comment above it or on its stored state, which lock or queue guards it, or why it needs none. [More](reference/swift.md#swift-5)
**Check:** `git grep -n -B2 '@unchecked Sendable' -- '*.swift'`, against #305's list; Review.

### 6. `DispatchQueue` only where an API needs one
Use a `DispatchQueue` only where an Apple API takes one, as a private serial queue for blocking I/O, or as `DispatchQueue.main.async` to run after the current run-loop turn, saying why in a one-line comment; everything else is Swift concurrency. [More](reference/swift.md#swift-6)
**Check:** `SourceLintTests.noMainQueue` for `DispatchQueue.main` in ForgeUI and the Gallery, with each exception's reason in `LintAllowlist`, and the repo check's `rules` check (`scripts/check.repo.sh`) in `App/`, `Extensions/` and the other UI packages; `git grep -n DispatchQueue -- '*.swift'` for the rest; Review.

## State

### 7. Views never reach for `.shared`
A view gets its stores through the environment or its `init` (the app passes them in once, at the root), never from a singleton; App Intents, notifications, background work and immutable caches may use `.shared`. [More](reference/swift.md#swift-7)
**Check:** `git grep -n '\.shared' -- 'App/Sources/**/*View.swift'`, against #307's list; Review.

## Strings

### 8. The English text is the key
User-facing text is written in English in the source and looked up in the String Catalog: `Text("…")` and other `LocalizedStringKey` initializers in a view, `String(localized:comment:)` with a comment saying where the text appears outside one, `bundle: .module` in a package, and the area's table (`tableName:` or `table:`) on the screens rebuilt in Phase 2. [More](reference/swift.md#swift-8)
**Check:** `SourceLintTests.noVerbatimTextInTheKit` for `Text(verbatim: "…")` with letters in ForgeUI, outside `#Preview` blocks and the DEBUG part of `#if DEBUG`; Review; Xcode's extraction fills the package and app catalogs.

## Accessibility

### 9. Accessibility ids are dotted kebab-case
An accessibility id is a stable, never-localized dotted path of kebab-case segments, `<area>.<element>[.<detail>]` (`browse.see-all.models`), and a Gallery entry's ids come from `context.id(_:)`. [More](reference/swift.md#swift-9)
**Check:** `git grep -n -E '(accessibilityIdentifier|context\.id)\("[^"]*[A-Z]' -- '*.swift'`, against #308's list.

## Builds

### 10. A preview that uses Debug-only code is Debug-only
Code that exists only for previews (a sample model, an `init(preview…)`) sits inside `#if DEBUG`, and so does every `#Preview` that names it, since a preview outside one compiles in Release, where that code is gone. [More](reference/swift.md#swift-10)
**Check:** `PreviewDebugLintTests` (`App/Tests`, in the `Unit` plan) for every `#Preview` in `App/Sources` and `Extensions/` that names a function, property, type or initializer label declared only inside `#if DEBUG`; a Release archive ([`app/size.md`](../app/size.md)).
