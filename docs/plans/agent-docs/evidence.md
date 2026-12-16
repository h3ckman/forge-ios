# Agent docs: the code behind the new rulebooks ([h3ckman/forge-ios#297](https://github.com/h3ckman/forge-ios/issues/297))

**Status:** draft, part of [`../agent-docs.md`](../agent-docs.md), for Alex's approval · **Updated:** 2026-12-16

What `docs/conventions/swift.md` and `testing.md` would write down, checked in the code at `d3a2ff1` (699 Swift files), with three call sites per rule. Where the code disagrees with the brief, the code wins and the row says so. Convention calls are the conventions lead's (#260), not Alex's; its three calls of 2026-12-16 are recorded in the rows below, and it reviews the SWIFT and TEST rules in PR A. Two follow-up issues come with PR A: the 15 `@unchecked Sendable` without a comment, and the 15 view files that use `.shared`.

## Swift (SW)

| Rule | Count | Call sites | Note |
|---|---|---|---|
| UI models are `@MainActor @Observable final class` | 45 of 45 | `App/Sources/Printer/PrinterStore.swift:10`; `Packages/CaptureKit/Sources/CaptureKit/LiveCamera.swift:22`; `Gallery/Sources/Shell/GalleryRoot.swift:153` | The brief said 45 of 46; the 46th match is a lint string. Attribute order varies (Gallery writes `@Observable @MainActor`); the rule doesn't care |
| Heavy work leaves the main actor with `Sendable` values; the result is assigned back on main after `await …value` | 52 `Task.detached` (9 not awaited) | `App/Sources/Create/ScanModelSession.swift:357`; `Packages/ModelViewer/Sources/ModelViewer/Canvas/CanvasScene.swift:158`; `Packages/CaptureKit/Sources/CaptureKit/ARCamera.swift:166` | `await MainActor.run` appears 7 times; assigning after `await` is the norm |
| `MainActor.assumeIsolated` only in callbacks Apple delivers on main | 12 | `App/Sources/Projects/ProjectsStore.swift:66`; `Packages/CaptureKit/Sources/CaptureKit/ARCamera.swift:399`; `Packages/CatalogKit/Sources/CatalogKitApple/SiteSignInApple.swift:92` | All 12 fit |
| `@unchecked Sendable` names its lock, queue or reason in a comment | 9 of 24 do | `Packages/CaptureKit/Sources/CaptureKit/PhotoCamera.swift:191`; `App/Sources/Printer/BonjourPrinterDiscovery.swift:33`; `Packages/PrinterKit/Sources/PrinterKit/Transport/URLSessionTransport.swift:39` | 14 don't, plus 1 borderline (`ProjectStore/FolderAccess.swift:136`): 11 hold an `NSLock` no comment names (8 in tests), 2 hold only `let`s, 1 (`CatalogKitTests.swift:360`, `Clock`) has neither. **Lead's call (2026-12-16):** the strict rule now, because `@unchecked` switches off the compiler's race check and the comment is what a reviewer checks instead. The 15 go in one issue, each with a real look at its synchronization. Check: grep for `@unchecked Sendable` with no comment on the line above |
| `DispatchQueue` only where an Apple API wants a queue, or a private serial queue for blocking I/O | 8 | `BonjourPrinterDiscovery.swift:34` (Network); `CaptureKit/CaptureControls.swift:44` (AVFoundation); `CaptureKit/PhotoCamera.swift:196` (AVFoundation) | The brief said "all such"; two aren't: `ARFrameRecorder.swift:121` (file I/O) and `Gallery/Sources/Shell/GalleryPerformance.swift:111` (`main.async` to the next run-loop turn). The rule's wording covers the first; the second goes to the lead in PR A's review |
| Swift 6 mode, complete checking, no default isolation, so `@MainActor` is written | — | `Config/Base.xcconfig:24–25` | No default-isolation setting anywhere; 11 of 13 packages declare `.v6`; tools versions 6.0–6.4 |
| Accessibility ids: stable, never localized, dotted | 762 (760 in the Gallery) | `App/Sources/System/DeveloperSettings.swift:120` (`developer.motionSpeed`); `Gallery/Sources/Browse/BrowseView.swift:135`; `Gallery/Sources/Registry/EntryContext.swift:20` (`context.id`) | **The style is split:** the app shell writes lowerCamel segments (`browse.seeAll`), the Gallery kebab-case (`kit.icon-tile`, 104 of 619 `context.id` parts). Three undotted (`Registry.swift:56` `environment-bar`). **Lead's call (2026-12-16):** a dotted path of kebab-case segments, `<area>.<element>[.<detail>]` (`browse.see-all.models`). Entry ids are kebab and double as snapshot file names. No UI test reads an identifier yet, so the lowerCamel ones are renamed in PR A or a small follow-up, listed in its PR. Check: grep for `accessibilityIdentifier("…[A-Z]` and `context.id("…[A-Z]` |
| Strings: the English text is the key; `String(localized:comment:)` outside views; `bundle: .module` in packages | 717 `String(localized:`, 78 with `comment:`; 361 `bundle: .module` | `App/Sources/ForgeApp.swift:29`; `Packages/ForgeUI/Sources/ForgeUI/Components/PrinterStateBadge.swift:18`; `Packages/ModelViewer/Sources/ModelViewer/Canvas/PlateCanvas.swift:39` | Only 4 `.xcstrings`, all in packages; App, Gallery and Extensions have none (Alex: rule stays; forge 04-words L105 adds them). Only 11 of App's 530 calls carry a comment |

## Testing (TEST)

| Rule | Count | Call sites | Note |
|---|---|---|---|
| Swift Testing everywhere; XCTest only for UI tests | 104 files vs 1 | `App/UITests/StoreScreenshots.swift:20` (the XCTest one); `Packages/PrinterKit/Tests/PrinterKitTests/ConformanceTests.swift:18`; `Gallery/Tests/RegistryTests.swift:8` | 889 `@Test` |
| Fakes at seams | — | `App/Tests/SlicingTests.swift:217` (`FakeSlicer: PlateSlicing`); `Packages/PrinterKit/Sources/PrinterKitConformance/ReplayServer.swift:7`; `Packages/PrinterKit/Tests/PrinterKitTests/Support/Mocks.swift:87` (`MockTransport`), `:141` (`MockHTTPClient`) | **There is no fake `SlicingEngine`.** `CLAUDE.md` L42 says tests use one; the seam is `PlateSlicing` one level up. The rulebook says what's true |
| A new snapshot suite goes in `Unit.xctestplan`'s `skippedTests` | — | `CLAUDE.md` L63 | Moves to TEST unchanged |
| A rule a script can decide becomes a source-lint test, with an allowlist that only shrinks | 3 tests | `Gallery/Tests/SourceLintTests.swift:10, 14, 18`; `Gallery/Tests/LintAllowlist.swift` | The lint scans only `Packages/ForgeUI/Sources` and `Gallery/Sources` (L101), not `App/`. Extending it is Phase 1's (the app's checks wait for it, forge `phase-0/conventions.md` L7) |
| Previews at every layout class | 3 of 24 `App/Sources/**/*View.swift` hold a `#Preview`; 95 in 14 files, mostly `*Previews.swift` | `App/Sources/Workspace/WorkspacePreviews.swift`; `App/Sources/Discover/DiscoverView.swift:288` | `swiftui-conventions.md` says app screens catch up in Phase 1 (decision C8); the rulebook keeps that note |

## Architecture lines for `CONVENTIONS.md`

| Rule | What the code shows |
|---|---|
| Only the app target imports engine packages | `App/Sources/Slicing/SlicerEngines.swift:9` is the one engine; the rest hold `any SlicingEngine` (`EngineSlicer.swift:14`) |
| Portable packages: Foundation and concurrency only | `portable.yml` L56 builds 7 (ProjectFormat, PrinterKit, ForgeTokens, ForgeAI, MeshKit, CatalogKit, Diagnostics). `CLAUDE.md` L32 lists 5 and names `ForgeCore`, which holds only a `LICENSE` |
| Views don't reach for `.shared` | **Not true today:** 15 of 24 `App/Sources/**/*View.swift` files do (29 lines, e.g. `DiscoverView.swift:14`, `RootView.swift:214`). **Lead's call (2026-12-16):** it's the rule, as Apple teaches it (dependencies through the environment or `init`, which keeps previews and snapshots deterministic). The 15 files go in one issue for Phase 1's screen rebuilds; no status in the rulebook. Check: review, and a grep for `\.shared` in view files against that issue's list |
| SPDX first | 699 of 699; the 13 `Package.swift` files carry it on line 2, after `// swift-tools-version:` |
| Which packages are MPL-2.0 | 10 `Packages/*/LICENSE` files; `Packages/README.md` matches; `CLAUDE.md` lists 7, `README.md` and `CONTRIBUTING.md` 5 |

## Commands

```bash
git grep -nE '@Observable' -- '*.swift'                    # then drop comments and the lint string
git grep -n 'Task\.detached' -- '*.swift'
git grep -n -B3 -A3 '@unchecked Sendable' -- '*.swift'
git grep -n 'DispatchQueue' -- '*.swift'
git grep -c '\.accessibilityIdentifier(' -- '*.swift'
git grep -oE 'String\(localized:' -- '*.swift'; git ls-files '*.xcstrings'
git grep -lE '^import (Testing|XCTest)' -- '*.swift'
```
