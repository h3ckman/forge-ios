---
paths:
  - "**/*.swift"
---

# How we write Swift

**Status:** Current · **Updated:** 2026-12-17 · [h3ckman/forge-ios#297](https://github.com/h3ckman/forge-ios/issues/297)

The rules for every `.swift` file and `Package.swift` in forge-ios: concurrency, where state lives, strings and accessibility ids. How SwiftUI views are written is [`swiftui.md`](swiftui.md) (SWIFTUI-n); what people see is [`ui.md`](ui.md) (UI-n). Cite these rules as `SWIFT-n`. Numbers never change: a retired rule keeps its number and says so, and a new rule takes the next number. Each rule ends with the check that covers it; "Review" means a person looks in the PR.

## Concurrency

### 1. Swift 6, complete checking, isolation written out
Every target builds in the Swift 6 language mode with complete concurrency checking. There's no default isolation, so a type or function that needs the main actor says `@MainActor`.
**Check:** `Config/Base.xcconfig` (`SWIFT_VERSION`, `SWIFT_STRICT_CONCURRENCY`) and each `Package.swift`'s tools version; the compiler.

### 2. UI models are `@MainActor @Observable final class`
A model a view reads is an `@Observable` class, isolated to the main actor and final. How views own and pass it is [SWIFTUI-6](swiftui.md#6-reference-models-are-observable-classes).
Examples: `App/Sources/Printer/PrinterStore.swift:10`, `Packages/CaptureKit/Sources/CaptureKit/LiveCamera.swift:22`, `Gallery/Sources/Shell/GalleryRoot.swift:153`.
**Check:** Review.

### 3. Heavy work leaves the main actor with `Sendable` values
Meshing, decoding and other work that takes long runs off the main actor, given only `Sendable` values; the result is assigned back on the main actor. Write it as a `nonisolated` async function marked `@concurrent` (Swift 6.2); a one-off closure uses `Task.detached` and awaits its `value`.
**Why:** the main actor draws the UI; a slow call there freezes it.

```swift
@concurrent
private nonisolated static func match(_ document: LogDocument, …) async throws -> [Int]

let mesh = await Task.detached(priority: .userInitiated) { scan.finished(choices) }.value
result = mesh
```

Examples: `App/Sources/Printer/Doctor/LogBrowser.swift:194` (`@concurrent`); `App/Sources/Create/ScanModelSession.swift:357`, `Packages/ModelViewer/Sources/ModelViewer/Canvas/CanvasScene.swift:158`, `Packages/CaptureKit/Sources/CaptureKit/ARCamera.swift:166` (`Task.detached`).
**Check:** Review.

### 4. `MainActor.assumeIsolated` only where Apple calls on main
Use it only inside a callback Apple documents as delivered on the main thread: an observer on `queue: .main`, a delegate method UIKit or AuthenticationServices calls on main. Anywhere else, hop with `await`.
Examples: `App/Sources/Projects/ProjectsStore.swift:66`, `Packages/CaptureKit/Sources/CaptureKit/ARCamera.swift:399`, `Packages/CatalogKit/Sources/CatalogKitApple/SiteSignInApple.swift:92`.
**Check:** Review.

### 5. `@unchecked Sendable` names what makes it safe
Every `@unchecked Sendable` type says, in a comment above it or on its stored state, which lock or queue guards it, or why it needs none (only `let`s of thread-safe types, an Apple type that is thread-safe but not marked `Sendable`).
**Why:** `@unchecked` turns off the compiler's race check; the comment is what a reviewer checks instead.
Examples: `App/Sources/Printer/BonjourPrinterDiscovery.swift:33` (its queue), `Packages/PrinterKit/Sources/PrinterKit/Transport/URLSessionTransport.swift:39` (the reason).
Sites without one yet: [h3ckman/forge-ios#305](https://github.com/h3ckman/forge-ios/issues/305).
**Check:** `git grep -n -B2 '@unchecked Sendable' -- '*.swift'`, against #305's list; Review.

### 6. `DispatchQueue` only where an API needs one
Use a `DispatchQueue` only where an Apple API takes one (AVFoundation, Network, a delegate queue), or as a private serial queue for blocking I/O, or as `DispatchQueue.main.async` to run after the current run-loop turn (after the frame commits), which Swift concurrency has no equivalent for; say why in a one-line comment. Everything else is Swift concurrency.
**Why:** `Task.yield()` on the main actor may resume within the same turn, before the frame is on screen.
Examples: `Packages/CaptureKit/Sources/CaptureKit/PhotoCamera.swift:195` (AVFoundation), `App/Sources/Printer/BonjourPrinterDiscovery.swift:34` (Network), `Packages/CaptureKit/Sources/CaptureKit/ARFrameRecorder.swift:121` (file writes), `Gallery/Sources/Shell/GalleryPerformance.swift:111` (after the first frame commits).
**Check:** `SourceLintTests.noMainQueue` for `DispatchQueue.main` in ForgeUI and the Gallery, with each exception's reason in `LintAllowlist`; `git grep -n DispatchQueue -- '*.swift'` for the rest; Review.

## State

### 7. Views never reach for `.shared`
A view gets its stores through the environment or its `init`, never from a singleton. The app passes its shared stores in once, at the root. App Intents, notifications and background work may use `.shared`, and so may immutable caches.
**Why:** a view that reads a singleton can't be previewed or snapshot-tested with sample data.

```swift
.environment(AppRouter.shared)      // at the root, once
@Environment(AppRouter.self) var router   // in the view
```

Views that still do: [h3ckman/forge-ios#307](https://github.com/h3ckman/forge-ios/issues/307), for Phase 1's screen rebuilds.
**Check:** `git grep -n '\.shared' -- 'App/Sources/**/*View.swift'`, against #307's list; Review.

## Strings

### 8. The English text is the key
User-facing text is written in English in the source and looked up in the String Catalog, never typed into a view any other way. In a view, `Text("…")` and other `LocalizedStringKey` initializers. Outside a view, `String(localized:comment:)`, with a comment that says where the text appears. In a package, add `bundle: .module`. Today only packages have catalogs; the app, the Gallery and the extensions get theirs in forge's [`04-words`](https://github.com/h3ckman/forge/blob/main/docs/plans/ui-overhaul/04-words.md).

```swift
String(localized: "Not connected", bundle: .module, comment: "Printer state")
```

Examples: `App/Sources/ForgeApp.swift:29`, `Packages/ForgeUI/Sources/ForgeUI/Components/PrinterStateBadge.swift:18`, `Packages/ModelViewer/Sources/ModelViewer/Canvas/PlateCanvas.swift:39`.
**Check:** `SourceLintTests.noVerbatimTextInTheKit` for `Text(verbatim: "…")` with letters in ForgeUI, outside `#Preview` blocks and the DEBUG part of `#if DEBUG`; Review; Xcode's extraction fills the package catalogs.

## Accessibility

### 9. Accessibility ids are dotted kebab-case
An accessibility id is a dotted path of kebab-case segments, `<area>.<element>[.<detail>]`: `browse.see-all.models`. Ids are stable and never localized. A Gallery entry's ids come from `context.id(_:)`, which prefixes the entry's id; entry ids also name snapshot files, so don't change one lightly.
Examples: `Gallery/Sources/EntryPage/TryItPreference.swift:57` (`settings.try-it.style`), `Gallery/Sources/Registry/EntryContext.swift:20`.
Ids still in lowerCamel: [h3ckman/forge-ios#308](https://github.com/h3ckman/forge-ios/issues/308) (the Gallery's; the 2 in `App/` change in Phase 1).
**Check:** `git grep -n -E '(accessibilityIdentifier|context\.id)\("[^"]*[A-Z]' -- '*.swift'`, against #308's list.
