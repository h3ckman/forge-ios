# Swift rules: the examples

**Status:** Current · **Updated:** 2026-12-17 · [h3ckman/forge-ios#310](https://github.com/h3ckman/forge-ios/issues/310)

The code samples, examples in the repo and open lists behind the rules in [`conventions/swift.md`](../conventions/swift.md), one heading per rule. The rules stay at three lines there (forge DOC-13); the detail lives here.

## SWIFT-3
**Heavy work leaves the main actor with `Sendable` values** ([the rule](../conventions/swift.md#3-heavy-work-leaves-the-main-actor-with-sendable-values))

```swift
@concurrent
private nonisolated static func match(_ document: LogDocument, …) async throws -> [Int]

let mesh = await Task.detached(priority: .userInitiated) { scan.finished(choices) }.value
result = mesh
```

Examples: `App/Sources/Printer/Doctor/LogBrowser.swift:194` (`@concurrent`); `App/Sources/Create/ScanModelSession.swift:357`, `Packages/ModelViewer/Sources/ModelViewer/Canvas/CanvasScene.swift:158`, `Packages/CaptureKit/Sources/CaptureKit/ARCamera.swift:166` (`Task.detached`).

## SWIFT-5
**`@unchecked Sendable` names what makes it safe** ([the rule](../conventions/swift.md#5-unchecked-sendable-names-what-makes-it-safe))

Examples: `App/Sources/Printer/BonjourPrinterDiscovery.swift:33` (its queue), `Packages/PrinterKit/Sources/PrinterKit/Transport/URLSessionTransport.swift:39` (the reason).
Sites without one yet: [h3ckman/forge-ios#305](https://github.com/h3ckman/forge-ios/issues/305).

## SWIFT-6
**`DispatchQueue` only where an API needs one** ([the rule](../conventions/swift.md#6-dispatchqueue-only-where-an-api-needs-one))

Examples: `Packages/CaptureKit/Sources/CaptureKit/PhotoCamera.swift:195` (AVFoundation), `App/Sources/Printer/BonjourPrinterDiscovery.swift:34` (Network), `Packages/CaptureKit/Sources/CaptureKit/ARFrameRecorder.swift:121` (file writes), `Gallery/Sources/Shell/GalleryPerformance.swift:111` (after the first frame commits).

## SWIFT-7
**Views never reach for `.shared`** ([the rule](../conventions/swift.md#7-views-never-reach-for-shared))

```swift
.environment(AppRouter.shared)      // at the root, once
@Environment(AppRouter.self) var router   // in the view
```

Views that still do: [h3ckman/forge-ios#307](https://github.com/h3ckman/forge-ios/issues/307), for Phase 1's screen rebuilds.

## SWIFT-8
**The English text is the key** ([the rule](../conventions/swift.md#8-the-english-text-is-the-key))

```swift
String(localized: "Not connected", bundle: .module, comment: "Printer state")
```

Examples: `App/Sources/ForgeApp.swift:29`, `Packages/ForgeUI/Sources/ForgeUI/Components/PrinterStateBadge.swift:18`, `Packages/ModelViewer/Sources/ModelViewer/Canvas/PlateCanvas.swift:39`.

## SWIFT-9
**Accessibility ids are dotted kebab-case** ([the rule](../conventions/swift.md#9-accessibility-ids-are-dotted-kebab-case))

Examples: `Gallery/Sources/EntryPage/TryItPreference.swift:57` (`settings.try-it.style`), `Gallery/Sources/Registry/EntryContext.swift:20`.
Ids still in lowerCamel: [h3ckman/forge-ios#308](https://github.com/h3ckman/forge-ios/issues/308) (the Gallery's; the 2 in `App/` change in Phase 1).
