# Packages

The app's Swift packages (D-35). They all start here; a package moves out (to `forge`, or its own repo) when a second app needs it, with its history. Built so far: `PrinterKit` ([forge-ios#3](https://github.com/h3ckman/forge-ios/issues/3); connectors [#9](https://github.com/h3ckman/forge-ios/issues/9), [#10](https://github.com/h3ckman/forge-ios/issues/10); records and preflight [#18](https://github.com/h3ckman/forge-ios/issues/18), [#19](https://github.com/h3ckman/forge-ios/issues/19)), `ProjectFormat` and `ProjectStore` ([forge-ios#5](https://github.com/h3ckman/forge-ios/issues/5)), `ForgeUI`'s layout helper, `ModelViewer`'s plate canvas ([forge-ios#12](https://github.com/h3ckman/forge-ios/issues/12)), and `CaptureKit`'s camera ([forge-ios#17](https://github.com/h3ckman/forge-ios/issues/17)); the others are placeholders holding only their license.

| Package | Kind | License | What it is |
|---|---|---|---|
| `ForgeCore` | Portable | MPL-2.0 | Domain models, units, errors, flows (slicing and preflight state machines) |
| `PrinterKit` | Portable | MPL-2.0 | Printers through connectors with capabilities (forge D-39): the `PrinterConnection` core, capability protocols, and a neutral `PrinterSnapshot`; connectors for Moonraker (Klipper), OctoPrint, and Export (Files, SD card, share sheet); saved printer records, discovery, and the remote-start preflight (D-17); `PrinterKitConformance`, the recorded-session kit every connector passes; and `pk-probe`, a read-only command-line check against a real printer. iOS 17 / macOS 14 and later. More connectors: [forge-ios#23](https://github.com/h3ckman/forge-ios/issues/23). Published as its own library once the API settles (D-35) |
| `ProjectFormat` | Portable | MPL-2.0 | Project folders: `ProjectScanner` infers groups, projects, and Unsorted from any folder without changing it (forge D-12 rev 5). Captures: `CaptureRecord` with `PartDimension`s whose readings carry source and tolerance (D-45; `spec/capture.schema.json`), `ProjectLayout` names, a small `forge.json`. Later: `forge.json`, `slice.json`, and provenance in 3MF metadata (D-42). G-code headers come from SlicerKit's GCodeKit |
| `ForgeTokens` | Portable | MPL-2.0 | Design-token values generated from `design/tokens/` |
| `CaptureKit` | Apple-only | MPL-2.0 | The Create camera (`LiveCamera`: ARKit + LiDAR depth, AVFoundation, or none), measuring from depth with honest tolerances, capture hints and angle coverage. Later: turntable capture, USDZ → STL, scale tools. iOS 26 / macOS 26 and later; the logic is tested with `swift test` |
| `ForgeUI` | Apple-only | AGPL-3.0 (the repo's) | Layout helper, SwiftUI tokens, shared controls |
| `ProjectStore` | Apple-only | AGPL-3.0 | Where the projects folder is (chosen folder as a security-scoped bookmark, or On My iPhone › Forge), scoped and coordinated reads, iCloud placeholder checks. `ProjectWriter` creates new projects in one coordinated write (only what Forge makes, D-12). Later: the iCloud container, change notifications, a SwiftData index |
| `ModelViewer` | Apple-only | AGPL-3.0 (`OrbitCamera.swift` MPL-2.0, to share with GCodeKitUI) | `PlateCanvas` (RealityKit) and the plate editor: STL/3MF/OBJ import, transforms, lay flat, fit, gizmos, undo, the orbit camera ([`docs/workspace.md`](../docs/workspace.md)). Later: the G-code canvas. iOS 26 / macOS 26 and later |
| `DesignKit` | Apple-only | AGPL-3.0 | Templates, geometry kernel (Manifold, Apache-2.0), on-device model prompts |
| `HubClient` | Apple-only | AGPL-3.0 | Generated from the hub's OpenAPI |
| `LiveActivityShared` | Apple-only | AGPL-3.0 | `ActivityAttributes` shared with the widget extension |

**Portable** = Foundation and Swift concurrency only (no SwiftUI, UIKit, Combine, SwiftData), built and tested on Linux in CI, so Android can reuse it later (D-29).

**MPL-2.0 packages** have their own `LICENSE` and must stay free of AGPL-derived code: written from scratch, never copied from OrcaSlicer, PrusaSlicer, or other AGPL sources (D-23). Each source file starts with `// SPDX-License-Identifier: MPL-2.0`. Packages without their own `LICENSE` are covered by the repo's AGPL-3.0.
